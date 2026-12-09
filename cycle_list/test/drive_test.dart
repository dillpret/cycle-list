import 'dart:async';

import 'package:cycle_list/src/backup_file.dart';
import 'package:cycle_list/src/drive_backup.dart';
import 'package:cycle_list/src/loop_controller.dart';
import 'package:cycle_list/src/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory stand-in for the Android file picker and document provider.
class FakeBridge implements BackupFileBridge {
  final files = <String, String>{};
  LinkedFile? nextPick;
  String? failWith; // error code for the next write/read
  bool corruptReadBack = false;
  final released = <String>[];
  int writes = 0;

  static const drive = 'com.google.android.apps.docs.storage';

  @override
  bool get available => true;

  @override
  Future<LinkedFile?> create(String suggestedName) async {
    final f = nextPick;
    if (f != null) files[f.uri] = '';
    return f;
  }

  @override
  Future<LinkedFile?> open() async => nextPick;

  @override
  Future<void> write(String uri, String text) async {
    if (failWith != null) throw BackupFileException(failWith!);
    writes++;
    files[uri] = text;
  }

  @override
  Future<String> read(String uri) async {
    if (failWith != null) throw BackupFileException(failWith!);
    final t = files[uri];
    if (t == null) throw BackupFileException('ENOENT');
    return corruptReadBack ? '$t!' : t;
  }

  @override
  Future<void> release(String uri) async => released.add(uri);
}

/// Timers that only fire when the test says so.
class ManualTimers {
  final pending = <(Duration, void Function())>[];
  Timer call(Duration d, void Function() fn) {
    final t = _FakeTimer();
    pending.add((
      d,
      () {
        if (t.isActive) fn();
      }
    ));
    return t;
  }

  void fireAll() {
    final now = List.of(pending);
    pending.clear();
    for (final (_, fn) in now) {
      fn();
    }
  }
}

class _FakeTimer implements Timer {
  bool _active = true;
  @override
  void cancel() => _active = false;
  @override
  bool get isActive => _active;
  @override
  int get tick => 0;
}

const file = LinkedFile(
    uri: 'content://drive/1',
    name: 'LoopNotes backup.json',
    authority: FakeBridge.drive);

void main() {
  late FakeBridge bridge;
  late ManualTimers timers;
  late LoopController loop;
  late DriveBackupController backup;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    bridge = FakeBridge();
    timers = ManualTimers();
    loop = LoopController(MemoryStorage());
    await loop.load();
    backup = DriveBackupController(loop, bridge: bridge, timer: timers.call);
    await backup.init();
  });

  test('provider names (DRIVE-01)', () {
    expect(file.provider, 'Google Drive');
    expect(
        const LinkedFile(
                uri: '',
                name: '',
                authority: 'com.android.externalstorage.documents')
            .provider,
        'This device');
  });

  test('create file links it and writes a first backup (DRIVE-02)', () async {
    expect(backup.state, BackupState.notLinked);
    bridge.nextPick = null;
    expect(await backup.createFile(), isFalse, reason: 'cancelled');
    expect(backup.linked, isFalse);

    bridge.nextPick = file;
    expect(await backup.createFile(), isTrue);
    expect(bridge.files[file.uri], loop.exportJson());
    expect(backup.state, BackupState.upToDate);
    expect(backup.lastBackupAt, isNotNull);
  });

  test('pick existing returns its contents without linking (DRIVE-02)',
      () async {
    bridge.files[file.uri] = 'old data';
    bridge.nextPick = file;
    final picked = await backup.pickExisting();
    expect(picked!.$2, 'old data');
    expect(backup.linked, isFalse);
    expect(bridge.writes, 0);

    await backup.adopt(picked.$1, backUpNow: true);
    expect(bridge.files[file.uri], loop.exportJson());
  });

  test('changes back up after the debounce, not before (DRIVE-03)', () async {
    bridge.nextPick = file;
    await backup.createFile();
    final writes = bridge.writes;

    loop.addItem('New');
    expect(backup.state, BackupState.pending);
    expect(bridge.writes, writes);
    expect(timers.pending.last.$1, DriveBackupController.debounce);

    loop.addItem('Another'); // restarts the wait
    timers.fireAll();
    await pumpEventQueue();
    expect(bridge.writes, writes + 1, reason: 'one write for both changes');
    expect(bridge.files[file.uri], loop.exportJson());
    expect(backup.state, BackupState.upToDate);
  });

  test('going to the background backs up straight away (DRIVE-03)', () async {
    bridge.nextPick = file;
    await backup.createFile();
    await backup.onAppPaused();
    final writes = bridge.writes;
    expect(writes, 1, reason: 'nothing changed');

    loop.addItem('New');
    await backup.onAppPaused();
    expect(bridge.writes, writes + 1);
    expect(backup.state, BackupState.upToDate);
  });

  test('read-back mismatch is an error and stays pending (DRIVE-04)', () async {
    bridge.nextPick = file;
    await backup.createFile();
    bridge.corruptReadBack = true;
    loop.addItem('New');
    expect(await backup.backupNow(), isFalse);
    expect(backup.state, BackupState.error);
    expect(backup.unreachable, isFalse);
    expect(backup.pending, isTrue);

    bridge.corruptReadBack = false;
    expect(await backup.backupNow(), isTrue);
    expect(backup.error, isNull);
  });

  test('lost file shows not reachable; unlink releases it (DRIVE-06)',
      () async {
    bridge.nextPick = file;
    await backup.createFile();
    bridge.failWith = 'ENOENT';
    expect(await backup.backupNow(), isFalse);
    expect(backup.unreachable, isTrue);
    expect(backup.error, 'Backup file not reachable');

    await backup.unlink();
    expect(backup.state, BackupState.notLinked);
    expect(bridge.released, [file.uri]);
  });

  test('restore reads the linked file (DRIVE-05)', () async {
    bridge.nextPick = file;
    await backup.createFile();
    expect(await backup.readLinked(), loop.exportJson());
  });

  test('link survives a restart', () async {
    bridge.nextPick = file;
    await backup.createFile();
    final again =
        DriveBackupController(loop, bridge: bridge, timer: timers.call);
    await again.init();
    expect(again.file!.uri, file.uri);
    expect(again.lastBackupAt, isNotNull);
  });
}
