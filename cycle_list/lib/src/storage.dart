import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the JSON document lives (DATA-05).
abstract class LoopStorage {
  Future<String?> read();
  Future<void> write(String data);

  /// Keeps a copy of data that could not be parsed, so it is never lost
  /// (DATA-07). Returns a human-readable description of where it went.
  Future<String> preserveUnreadable(String data);

  static LoopStorage platformDefault() =>
      kIsWeb ? PrefsStorage() : FileStorage();
}

/// Android, iOS and desktop: a JSON file in the app documents directory.
class FileStorage implements LoopStorage {
  static const fileName = 'loopnotes_data.json';

  Future<Directory> _dir() => getApplicationDocumentsDirectory();

  @override
  Future<String?> read() async {
    final file = File('${(await _dir()).path}/$fileName');
    return await file.exists() ? file.readAsString() : null;
  }

  @override
  Future<void> write(String data) async {
    final dir = await _dir();
    // Write to a temp file then rename, so a crash mid-write can't leave a
    // half-written document behind.
    final tmp = File('${dir.path}/$fileName.tmp');
    await tmp.writeAsString(data, flush: true);
    await tmp.rename('${dir.path}/$fileName');
  }

  @override
  Future<String> preserveUnreadable(String data) async {
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final name = 'loopnotes_data.unreadable-$stamp.json';
    await File('${(await _dir()).path}/$name').writeAsString(data);
    return name;
  }
}

/// Web: browser storage.
class PrefsStorage implements LoopStorage {
  static const key = 'loopnotes_data';

  @override
  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String data) async =>
      (await SharedPreferences.getInstance()).setString(key, data);

  @override
  Future<String> preserveUnreadable(String data) async {
    final name = '$key.unreadable-${DateTime.now().millisecondsSinceEpoch}';
    await (await SharedPreferences.getInstance()).setString(name, data);
    return name;
  }
}

/// In-memory storage, used by tests.
class MemoryStorage implements LoopStorage {
  String? data;
  final Map<String, String> preserved = {};

  MemoryStorage([this.data]);

  @override
  Future<String?> read() async => data;

  @override
  Future<void> write(String data) async => this.data = data;

  @override
  Future<String> preserveUnreadable(String data) async {
    final name = 'unreadable-${preserved.length}';
    preserved[name] = data;
    return name;
  }
}
