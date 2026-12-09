import 'dart:convert';

import 'package:http/http.dart' as http;

/// Metadata of the backup file on Drive.
class DriveFile {
  final String id;
  final DateTime? modifiedTime;
  const DriveFile(this.id, this.modifiedTime);
}

/// Minimal Google Drive v3 REST client for the single backup file
/// (DRIVE-03). Uses the `drive.file` scope, so it only ever sees files this
/// app created.
class DriveApi {
  DriveApi(this._tokenProvider, {http.Client? client})
      : _client = client ?? http.Client();

  static const folderName = 'LoopNotes';
  static const fileName = 'loopnotes_backup.json';
  static const _folderMime = 'application/vnd.google-apps.folder';
  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const _upload = 'https://www.googleapis.com/upload/drive/v3/files';

  final Future<String> Function() _tokenProvider;
  final http.Client _client;

  Future<Map<String, String>> _headers([Map<String, String>? extra]) async =>
      {'Authorization': 'Bearer ${await _tokenProvider()}', ...?extra};

  Future<List<dynamic>> _query(String q, String fields) async {
    final uri = Uri.parse(_api).replace(queryParameters: {
      'q': q,
      'spaces': 'drive',
      'fields': 'files($fields)',
      'orderBy': 'modifiedTime desc',
    });
    final res = await _client.get(uri, headers: await _headers());
    _check(res);
    return (jsonDecode(res.body) as Map<String, dynamic>)['files'] as List;
  }

  Future<String?> _findFolderId() async {
    final files = await _query(
        "name = '$folderName' and mimeType = '$_folderMime' and trashed = false",
        'id');
    return files.isEmpty ? null : (files.first as Map)['id'] as String;
  }

  Future<String> _ensureFolderId() async {
    final existing = await _findFolderId();
    if (existing != null) return existing;
    final res = await _client.post(
      Uri.parse('$_api?fields=id'),
      headers: await _headers({'Content-Type': 'application/json'}),
      body: jsonEncode({'name': folderName, 'mimeType': _folderMime}),
    );
    _check(res);
    return (jsonDecode(res.body) as Map<String, dynamic>)['id'] as String;
  }

  /// The backup file, or null if there isn't one yet.
  Future<DriveFile?> findBackup() async {
    final folder = await _findFolderId();
    if (folder == null) return null;
    final files = await _query(
        "name = '$fileName' and '$folder' in parents and trashed = false",
        'id,modifiedTime');
    if (files.isEmpty) return null;
    final f = files.first as Map<String, dynamic>;
    final t = f['modifiedTime'];
    return DriveFile(f['id'] as String, t is String ? DateTime.parse(t) : null);
  }

  /// Creates or overwrites the backup file with [json].
  Future<void> upload(String json) async {
    final existing = await findBackup();
    if (existing != null) {
      final res = await _client.patch(
        Uri.parse('$_upload/${existing.id}?uploadType=media'),
        headers: await _headers({'Content-Type': 'application/json'}),
        body: json,
      );
      _check(res);
      return;
    }
    final folder = await _ensureFolderId();
    const boundary = 'loopnotes-boundary';
    final body = '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '${jsonEncode({
          'name': fileName,
          'parents': [folder],
          'mimeType': 'application/json',
        })}\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json\r\n\r\n'
        '$json\r\n'
        '--$boundary--';
    final res = await _client.post(
      Uri.parse('$_upload?uploadType=multipart'),
      headers: await _headers(
          {'Content-Type': 'multipart/related; boundary=$boundary'}),
      body: body,
    );
    _check(res);
  }

  /// Downloads the backup file's contents.
  Future<String> download(DriveFile file) async {
    final res = await _client.get(Uri.parse('$_api/${file.id}?alt=media'),
        headers: await _headers());
    _check(res);
    return utf8.decode(res.bodyBytes);
  }

  void _check(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw DriveException(res.statusCode, res.body);
    }
  }
}

class DriveException implements Exception {
  final int status;
  final String body;
  DriveException(this.status, this.body);
  @override
  String toString() => 'Drive request failed ($status): $body';
}
