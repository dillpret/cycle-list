import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_file.dart';
import 'loop_controller.dart';

typedef TimerFactory = Timer Function(Duration, void Function());

enum BackupState { notLinked, upToDate, pending, running, error }

/// Google Drive backup through one linked file (07-google-drive-backup.md).
///
/// The user picks or creates a backup file once with the system file picker.
/// After that the app overwrites it with the full JSON document a short while
/// after each change, and straight away when the app goes to the background.
class DriveBackupController extends ChangeNotifier {
  DriveBackupController(
    this._loop, {
    BackupFileBridge? bridge,
    TimerFactory? timer,
    DateTime Function()? now,
  })  : _bridge = bridge ?? AndroidBackupFileBridge(),
        _timer = timer ?? Timer.new,
        _now = now ?? DateTime.now;

  static const fileName = 'LoopNotes backup.json';

  /// Wait this long after the last change before backing up (DRIVE-03).
  static const debounce = Duration(minutes: 2);
  static const _prefsKey = 'drive_backup';

  final LoopController _loop;
  final BackupFileBridge _bridge;
  final TimerFactory _timer;
  final DateTime Function() _now;

  LinkedFile? file;
  DateTime? lastBackupAt;
  bool running = false;
  bool _dirty = false;
  int _seenRevision = 0;
  Timer? _pendingTimer;

  /// Why the last backup failed, or null.
  String? error;

  /// The linked file could not be opened any more (DRIVE-06).
  bool unreachable = false;

  bool get available => _bridge.available;
  bool get linked => file != null;
  bool get pending => _dirty;

  BackupState get state {
    if (!linked) return BackupState.notLinked;
    if (running) return BackupState.running;
    if (error != null) return BackupState.error;
    return _dirty ? BackupState.pending : BackupState.upToDate;
  }

  Future<void> init() async {
    if (!available) return;
    final raw = (await SharedPreferences.getInstance()).getString(_prefsKey);
    if (raw != null) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        file = LinkedFile.fromJson(json['file']);
        final last = json['lastBackupAt'];
        lastBackupAt = last is String ? DateTime.tryParse(last) : null;
        _dirty = json['dirty'] == true;
      } catch (e) {
        debugPrint('Ignoring unreadable backup settings: $e');
      }
    }
    _seenRevision = _loop.revision;
    _loop.addListener(_onDataChanged);
    if (_dirty) _schedule();
    notifyListeners();
  }

  @override
  void dispose() {
    _loop.removeListener(_onDataChanged);
    _pendingTimer?.cancel();
    super.dispose();
  }

  void _onDataChanged() {
    if (_loop.revision == _seenRevision) return;
    _seenRevision = _loop.revision;
    if (!linked) return;
    if (!_dirty) {
      _dirty = true;
      _save();
      notifyListeners();
    }
    _schedule();
  }

  void _schedule() {
    _pendingTimer?.cancel();
    _pendingTimer = _timer(debounce, () => backupNow());
  }

  /// Creates a new backup file and writes the first backup (DRIVE-02).
  /// Returns false if the user cancelled the picker.
  Future<bool> createFile() async {
    final picked = await _bridge.create(fileName);
    if (picked == null) return false;
    await _link(picked);
    await backupNow();
    return true;
  }

  /// Lets the user pick an existing file. Returns the file and its contents
  /// without linking it yet, or null if cancelled (DRIVE-02).
  Future<(LinkedFile, String)?> pickExisting() async {
    final picked = await _bridge.open();
    if (picked == null) return null;
    String text;
    try {
      text = await _bridge.read(picked.uri);
    } on BackupFileException {
      text = '';
    }
    return (picked, text);
  }

  /// Links a file returned by [pickExisting]. When [backUpNow] is true the
  /// current data is written to it straight away.
  Future<void> adopt(LinkedFile picked, {required bool backUpNow}) async {
    await _link(picked);
    if (backUpNow) {
      await backupNow();
    }
  }

  Future<void> _link(LinkedFile picked) async {
    final old = file;
    if (old != null && old.uri != picked.uri) {
      await _bridge.release(old.uri).catchError((_) {});
    }
    file = picked;
    error = null;
    unreachable = false;
    _dirty = true;
    await _save();
    notifyListeners();
  }

  /// Writes the current data to the linked file and reads it back to check
  /// it (DRIVE-04). Never throws: failures are reported through [error].
  /// Returns true on success.
  Future<bool> backupNow() async {
    final target = file;
    if (target == null) return false;
    if (running) return false;
    _pendingTimer?.cancel();
    running = true;
    notifyListeners();
    final revision = _loop.revision;
    final json = _loop.exportJson();
    try {
      await _bridge.write(target.uri, json);
      final back = await _bridge.read(target.uri);
      if (back != json) {
        throw BackupFileException('EIO', 'Read-back did not match');
      }
      lastBackupAt = _now();
      error = null;
      unreachable = false;
      _dirty = _loop.revision != revision;
      return true;
    } on BackupFileException catch (e) {
      debugPrint('Backup failed: $e');
      unreachable = e.unreachable;
      error = e.unreachable
          ? 'Backup file not reachable'
          : 'Could not write the backup file';
      _dirty = true;
      return false;
    } finally {
      running = false;
      await _save();
      notifyListeners();
      if (_dirty && error == null) _schedule();
    }
  }

  /// The app went to the background (DRIVE-03).
  Future<void> onAppPaused() async {
    if (linked && _dirty && !running) await backupNow();
  }

  /// Reads the linked file for a restore (DRIVE-05). Throws
  /// [BackupFileException] if it can't be read.
  Future<String> readLinked() async {
    final target = file;
    if (target == null) throw BackupFileException('ENOENT', 'Not linked');
    try {
      return await _bridge.read(target.uri);
    } on BackupFileException catch (e) {
      if (e.unreachable) {
        unreachable = true;
        error = 'Backup file not reachable';
        notifyListeners();
      }
      rethrow;
    }
  }

  /// Stops backing up and forgets the file (DRIVE-06). The file itself stays.
  Future<void> unlink() async {
    final old = file;
    _pendingTimer?.cancel();
    file = null;
    error = null;
    unreachable = false;
    _dirty = false;
    lastBackupAt = null;
    await _save();
    notifyListeners();
    if (old != null) await _bridge.release(old.uri).catchError((_) {});
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _prefsKey,
        jsonEncode({
          'file': file?.toJson(),
          'lastBackupAt': lastBackupAt?.toIso8601String(),
          'dirty': _dirty,
        }));
  }
}
