import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A file the user picked through the system file picker (DRIVE-02).
class LinkedFile {
  final String uri;
  final String name;
  final String authority;
  const LinkedFile(
      {required this.uri, required this.name, required this.authority});

  Map<String, dynamic> toJson() =>
      {'uri': uri, 'name': name, 'authority': authority};

  static LinkedFile? fromJson(Object? json) {
    if (json is! Map) return null;
    final uri = json['uri'], name = json['name'], authority = json['authority'];
    if (uri is! String || name is! String || authority is! String) return null;
    return LinkedFile(uri: uri, name: name, authority: authority);
  }

  /// "Google Drive" for Drive's document provider, otherwise a readable name.
  String get provider {
    if (authority.startsWith('com.google.android.apps.docs')) {
      return 'Google Drive';
    }
    if (authority == 'com.android.externalstorage.documents') {
      return 'This device';
    }
    if (authority == 'com.android.providers.downloads.documents') {
      return 'Downloads';
    }
    return authority.isEmpty ? 'File' : authority;
  }
}

/// A failed read or write. [code] is ENOENT (file gone), EPERM (access
/// lost) or EIO.
class BackupFileException implements Exception {
  final String code;
  final String? message;
  BackupFileException(this.code, [this.message]);

  bool get unreachable => code == 'ENOENT' || code == 'EPERM';

  @override
  String toString() => 'BackupFileException($code): $message';
}

/// Access to one user-picked file that the app may keep writing to.
abstract class BackupFileBridge {
  /// Whether this platform can link a file (Android only).
  bool get available;

  /// Opens the "create document" picker. Null if cancelled.
  Future<LinkedFile?> create(String suggestedName);

  /// Opens the "open document" picker. Null if cancelled.
  Future<LinkedFile?> open();

  Future<void> write(String uri, String text);
  Future<String> read(String uri);
  Future<void> release(String uri);
}

/// Android implementation, backed by MainActivity.kt.
class AndroidBackupFileBridge implements BackupFileBridge {
  static const _channel = MethodChannel('loopnotes/backup_file');

  @override
  bool get available =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<LinkedFile?> create(String suggestedName) =>
      _pick('create', {'name': suggestedName, 'mime': 'application/json'});

  @override
  Future<LinkedFile?> open() => _pick('open', const {});

  Future<LinkedFile?> _pick(String method, Map<String, Object> args) =>
      _guard(() async => LinkedFile.fromJson(
          await _channel.invokeMethod<Map<Object?, Object?>>(method, args)));

  @override
  Future<void> write(String uri, String text) =>
      _guard(() => _channel.invokeMethod('write', {'uri': uri, 'text': text}));

  @override
  Future<String> read(String uri) => _guard(() async =>
      await _channel.invokeMethod<String>('read', {'uri': uri}) ?? '');

  @override
  Future<void> release(String uri) =>
      _guard(() => _channel.invokeMethod('release', {'uri': uri}));

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (e) {
      throw BackupFileException(e.code, e.message);
    }
  }
}
