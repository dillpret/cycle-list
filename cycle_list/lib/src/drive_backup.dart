import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'drive_api.dart';
import 'drive_config.dart';
import 'loop_controller.dart';

const driveScopes = ['https://www.googleapis.com/auth/drive.file'];

/// Google account access, behind an interface so tests can fake it.
abstract class DriveAuth {
  /// Whether Drive backup can be offered on this platform and build.
  bool get supported;

  /// Prepares sign-in. Returns the email if already signed in.
  Future<String?> init();

  /// Interactive sign-in. Returns the email.
  Future<String> signIn();

  Future<void> signOut();

  /// An access token for [driveScopes], or null if one can't be had without
  /// [interactive] prompting.
  Future<String?> accessToken({required bool interactive});
}

class GoogleDriveAuth implements DriveAuth {
  GoogleSignInAccount? _user;

  @override
  bool get supported =>
      googleServerClientId.isNotEmpty &&
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<String?> init() async {
    await GoogleSignIn.instance
        .initialize(serverClientId: googleServerClientId);
    try {
      _user = await GoogleSignIn.instance.attemptLightweightAuthentication();
    } catch (e) {
      debugPrint('Silent Google sign-in failed: $e');
    }
    return _user?.email;
  }

  @override
  Future<String> signIn() async {
    _user = await GoogleSignIn.instance.authenticate(scopeHint: driveScopes);
    // Ask for Drive access straight away, while the user is here.
    await _user!.authorizationClient.authorizeScopes(driveScopes);
    return _user!.email;
  }

  @override
  Future<void> signOut() async {
    _user = null;
    await GoogleSignIn.instance.disconnect();
  }

  @override
  Future<String?> accessToken({required bool interactive}) async {
    final client = _user?.authorizationClient;
    if (client == null) return null;
    final silent = await client.authorizationForScopes(driveScopes);
    if (silent != null) return silent.accessToken;
    if (!interactive) return null;
    return (await client.authorizeScopes(driveScopes)).accessToken;
  }
}

/// State and actions for Google Drive backup (07-google-drive-backup.md).
class DriveBackupController extends ChangeNotifier {
  DriveBackupController(
    this._loop, {
    DriveAuth? auth,
    DriveApi Function(Future<String> Function() token)? apiFactory,
  })  : _auth = auth ?? GoogleDriveAuth(),
        _apiFactory = apiFactory ?? ((t) => DriveApi(t));

  static const _lastBackupKey = 'drive_last_backup';
  static const _autoKey = 'drive_auto_backup';

  final LoopController _loop;
  final DriveAuth _auth;
  final DriveApi Function(Future<String> Function() token) _apiFactory;

  bool get supported => _auth.supported;
  String? email;
  DateTime? lastBackupAt;
  bool autoBackup = true;
  bool busy = false;
  int _backedUpRevision = 0;

  bool get signedIn => email != null;

  Future<void> init() async {
    if (!supported) return;
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getString(_lastBackupKey);
    lastBackupAt = last == null ? null : DateTime.tryParse(last);
    autoBackup = prefs.getBool(_autoKey) ?? true;
    _backedUpRevision = _loop.revision;
    try {
      email = await _auth.init();
    } catch (e) {
      debugPrint('Google sign-in unavailable: $e');
    }
    notifyListeners();
  }

  Future<void> signIn() => _run(() async {
        email = await _auth.signIn();
      });

  Future<void> signOut() => _run(() async {
        await _auth.signOut();
        email = null;
      });

  Future<void> setAutoBackup(bool value) async {
    autoBackup = value;
    notifyListeners();
    await (await SharedPreferences.getInstance()).setBool(_autoKey, value);
  }

  /// Uploads the current data (DRIVE-03).
  Future<void> backupNow() => _run(() => _backup(interactive: true));

  /// Downloads the backup's JSON, or null if there is no backup (DRIVE-04).
  Future<String?> fetchBackup() async {
    String? result;
    await _run(() async {
      final api = _api(interactive: true);
      final file = await api.findBackup();
      result = file == null ? null : await api.download(file);
    });
    return result;
  }

  /// Called when the app goes to the background (DRIVE-05).
  Future<void> onAppPaused() async {
    if (!supported || !signedIn || !autoBackup || busy) return;
    if (_loop.revision == _backedUpRevision) return;
    try {
      await _run(() => _backup(interactive: false));
    } catch (e) {
      debugPrint('Automatic backup failed: $e');
    }
  }

  DriveApi _api({required bool interactive}) => _apiFactory(() async {
        final token = await _auth.accessToken(interactive: interactive);
        if (token == null) throw StateError('Google Drive access is needed');
        return token;
      });

  Future<void> _backup({required bool interactive}) async {
    final revision = _loop.revision;
    await _api(interactive: interactive).upload(_loop.exportJson());
    _backedUpRevision = revision;
    lastBackupAt = DateTime.now();
    await (await SharedPreferences.getInstance())
        .setString(_lastBackupKey, lastBackupAt!.toIso8601String());
  }

  Future<void> _run(Future<void> Function() action) async {
    busy = true;
    notifyListeners();
    try {
      await action();
    } finally {
      busy = false;
      notifyListeners();
    }
  }
}
