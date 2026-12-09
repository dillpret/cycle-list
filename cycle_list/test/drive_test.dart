import 'dart:convert';

import 'package:cycle_list/src/drive_api.dart';
import 'package:cycle_list/src/drive_backup.dart';
import 'package:cycle_list/src/loop_controller.dart';
import 'package:cycle_list/src/storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A tiny in-memory Drive that understands the calls DriveApi makes.
class FakeDrive {
  final files = <String, Map<String, dynamic>>{};
  final requests = <String>[];
  var _next = 0;

  late final client = MockClient((req) async {
    requests.add('${req.method} ${req.url.path}');
    expect(req.headers['Authorization'], 'Bearer token');
    final path = req.url.path;
    if (req.method == 'GET' && path == '/drive/v3/files') {
      final q = req.url.queryParameters['q']!;
      final matches = files.entries.where((e) {
        final f = e.value;
        if (!q.contains("name = '${f['name']}'")) return false;
        if (q.contains('in parents') &&
            !q.contains("'${(f['parents'] as List?)?.first}' in parents")) {
          return false;
        }
        return true;
      });
      return http.Response(
          jsonEncode({
            'files': [
              for (final m in matches)
                {'id': m.key, 'modifiedTime': '2026-12-09T10:00:00Z'}
            ]
          }),
          200);
    }
    if (req.method == 'POST' && path == '/drive/v3/files') {
      final id = 'id${_next++}';
      files[id] = jsonDecode(req.body) as Map<String, dynamic>;
      return http.Response(jsonEncode({'id': id}), 200);
    }
    if (req.method == 'POST' && path == '/upload/drive/v3/files') {
      final parts = req.body.split('\r\n\r\n');
      final meta = jsonDecode(parts[1].split('\r\n').first);
      final content = parts[2].split('\r\n--').first;
      final id = 'id${_next++}';
      files[id] = {...meta, 'content': content};
      return http.Response(jsonEncode({'id': id}), 200);
    }
    if (req.method == 'PATCH' && path.startsWith('/upload/drive/v3/files/')) {
      files[path.split('/').last]!['content'] = req.body;
      return http.Response('{}', 200);
    }
    if (req.method == 'GET' && req.url.queryParameters['alt'] == 'media') {
      return http.Response(files[path.split('/').last]!['content'], 200);
    }
    return http.Response('not found', 404);
  });

  DriveApi api() => DriveApi(() async => 'token', client: client);
}

class FakeAuth implements DriveAuth {
  String? email;
  bool canSilentlyAuthorize = true;

  @override
  bool get supported => true;
  @override
  Future<String?> init() async => email;
  @override
  Future<String> signIn() async => email = 'me@example.com';
  @override
  Future<void> signOut() async => email = null;
  @override
  Future<String?> accessToken({required bool interactive}) async =>
      email == null || (!interactive && !canSilentlyAuthorize) ? null : 'token';
}

void main() {
  group('DriveApi (DRIVE-03)', () {
    test('first upload creates the folder and file, later ones overwrite',
        () async {
      final drive = FakeDrive();
      final api = drive.api();
      expect(await api.findBackup(), isNull);

      await api.upload('{"v":1}');
      expect(drive.files.values.where((f) => f['name'] == 'LoopNotes'),
          hasLength(1));
      final backup = await api.findBackup();
      expect(backup, isNotNull);
      expect(await api.download(backup!), '{"v":1}');

      await api.upload('{"v":2}');
      expect(drive.files, hasLength(2), reason: 'no duplicate files');
      expect(await api.download((await api.findBackup())!), '{"v":2}');
    });

    test('errors throw DriveException', () async {
      final api = DriveApi(() async => 'token',
          client: MockClient((_) async => http.Response('nope', 403)));
      expect(api.findBackup(), throwsA(isA<DriveException>()));
    });
  });

  group('DriveBackupController', () {
    late FakeDrive drive;
    late FakeAuth auth;
    late LoopController loop;
    late DriveBackupController backup;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      drive = FakeDrive();
      auth = FakeAuth();
      loop = LoopController(MemoryStorage());
      await loop.load();
      backup = DriveBackupController(loop,
          auth: auth,
          apiFactory: (token) => DriveApi(token, client: drive.client));
      await backup.init();
    });

    test('sign in, back up now and restore (DRIVE-02..04)', () async {
      expect(backup.signedIn, isFalse);
      await backup.signIn();
      expect(backup.email, 'me@example.com');
      expect(await backup.fetchBackup(), isNull);

      await backup.backupNow();
      expect(backup.lastBackupAt, isNotNull);
      expect(await backup.fetchBackup(), loop.exportJson());
    });

    test('auto backup only when signed in, enabled and changed (DRIVE-05)',
        () async {
      await backup.onAppPaused();
      expect(drive.requests, isEmpty, reason: 'signed out');

      await backup.signIn();
      await backup.onAppPaused();
      expect(drive.requests, isEmpty, reason: 'nothing changed');

      loop.addItem('New');
      await backup.setAutoBackup(false);
      await backup.onAppPaused();
      expect(drive.requests, isEmpty, reason: 'disabled');

      await backup.setAutoBackup(true);
      await backup.onAppPaused();
      expect(await backup.fetchBackup(), loop.exportJson());

      drive.requests.clear();
      await backup.onAppPaused();
      expect(drive.requests, isEmpty, reason: 'already backed up');
    });

    test('auto backup never prompts', () async {
      await backup.signIn();
      auth.canSilentlyAuthorize = false;
      loop.addItem('New');
      await backup.onAppPaused();
      expect(drive.files, isEmpty);
      expect(backup.busy, isFalse);
    });

    test('sign out', () async {
      await backup.signIn();
      await backup.signOut();
      expect(backup.signedIn, isFalse);
    });
  });
}
