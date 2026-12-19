import 'dart:async' show TimeoutException;
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:xml/xml.dart';

import '../../models/answer_review.dart';
import '../../models/backup.dart';
import '../../models/chat_message.dart';
import '../../models/context_checkpoint.dart';
import '../../models/conversation.dart';
import '../../models/file_record.dart';
import '../../models/workspace_config.dart';
import '../memory_store.dart';
import '../file/generated_video_store.dart';
import '../video/video_backup_codec.dart';
import '../video/video_job_manager.dart';
import '../chat/chat_service.dart';
import '../chat/storage/chat_backup_restorer.dart';
import '../chat/storage/message_part_codec.dart';
import '../logging/flutter_logger.dart';
import '../../providers/mcp_provider.dart';
import 'dropbox_auth_service.dart';
import '../../../utils/app_directories.dart';
import 'backup_encryption.dart';
import 'backup_preflight.dart';
import 'backup_preferences.dart';

export 'backup_preferences.dart';

class DataSync {
  final ChatService chatService;
  DataSync({required this.chatService});

  // ===== Dropbox helpers =====
  static String _escapeDropboxHeaderJson(Map<String, dynamic> map) {
    final raw = jsonEncode(map);
    final sb = StringBuffer();
    for (final rune in raw.runes) {
      if (rune > 127) {
        sb.write('\\u${rune.toRadixString(16).padLeft(4, '0')}');
      } else {
        sb.writeCharCode(rune);
      }
    }
    return sb.toString();
  }

  Future<DropboxConfig> _ensureDropboxConfig(DropboxConfig cfg) async {
    if ((cfg.isExpired || cfg.accessToken.isEmpty) &&
        cfg.refreshToken.isNotEmpty) {
      try {
        return await DropboxAuthService.refreshAccessToken(cfg);
      } catch (_) {}
    }
    return cfg;
  }

  Future<void> testDropbox(DropboxConfig cfg) async {
    final active = await _ensureDropboxConfig(cfg);
    if (!active.isConnected) throw Exception('Dropbox未連結');
    final uri = Uri.https('api.dropboxapi.com', '/2/users/get_current_account');
    final res = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer ${active.accessToken}',
            'Content-Type': 'application/json',
          },
          body: 'null',
        )
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw Exception('Dropbox 測試連線失敗 (${res.statusCode}): ${res.body}');
    }
  }

  Future<String> backupToDropbox(DropboxConfig cfg, {String? password}) async {
    final active = await _ensureDropboxConfig(cfg);
    if (!active.isConnected) throw Exception('Dropbox未連結');

    final file = await prepareBackupFile(
      WebDavConfig(
        includeChats: active.includeChats,
        includeFiles: active.includeFiles,
      ),
      password: password,
    );
    try {
      final cleanPath = active.path
          .trim()
          .replaceAll(RegExp(r'^/+'), '')
          .replaceAll(RegExp(r'/+$'), '');
      final dropboxFilePath = cleanPath.isEmpty
          ? '/${p.basename(file.path)}'
          : '/$cleanPath/${p.basename(file.path)}';

      final uri = Uri.https('content.dropboxapi.com', '/2/files/upload');

      final req = http.StreamedRequest('POST', uri);
      req.headers.addAll({
        'Authorization': 'Bearer ${active.accessToken}',
        'Dropbox-API-Arg': _escapeDropboxHeaderJson({
          'path': dropboxFilePath,
          'mode': {'.tag': 'overwrite'},
          'autorename': false,
          'mute': false,
          'strict_conflict': false,
        }),
        'Content-Type': 'application/octet-stream',
      });

      req.contentLength = await file.length();
      // Start send() first so the request sink has a consumer; addStream then
      // applies backpressure instead of buffering the whole zip in memory.
      final responseFuture = req.send();
      final uploadFuture = _streamFileToRequest(file, req);
      try {
        // Increase timeout to 30 minutes to allow slow connections to upload large backup files
        final streamedRes = await responseFuture.timeout(
          const Duration(minutes: 30),
        );
        final res = await http.Response.fromStream(streamedRes);
        await uploadFuture;

        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('Dropbox 上傳失敗 (${res.statusCode}): ${res.body}');
        }
        return dropboxFilePath;
      } catch (_) {
        await _settleUpload(uploadFuture);
        rethrow;
      }
    } finally {
      try {
        await file.delete();
      } catch (error) {
        FlutterLogger.log(
          'Backup temp file cleanup failed: $error',
          tag: 'backup',
        );
      }
    }
  }

  Future<List<BackupFileItem>> listDropboxBackupFiles(DropboxConfig cfg) async {
    final active = await _ensureDropboxConfig(cfg);
    if (!active.isConnected) return [];

    final cleanPath = active.path
        .trim()
        .replaceAll(RegExp(r'^/+'), '')
        .replaceAll(RegExp(r'/+$'), '');
    final folderPath = cleanPath.isEmpty ? '' : '/$cleanPath';

    final uri = Uri.https('api.dropboxapi.com', '/2/files/list_folder');
    final res = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer ${active.accessToken}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'path': folderPath,
            'recursive': false,
            'include_media_info': false,
            'include_deleted': false,
          }),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode != 200) {
      if (res.body.contains('path/not_found')) return [];
      throw Exception('Dropbox 讀取列表失敗 (${res.statusCode}): ${res.body}');
    }

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final entries = (json['entries'] as List?) ?? [];
    final items = <BackupFileItem>[];

    for (final ent in entries) {
      if (ent is Map && ent['.tag'] == 'file') {
        final name = (ent['name'] as String?) ?? '';
        final pathDisplay = (ent['path_display'] as String?) ?? name;
        final size = (ent['size'] as int?) ?? 0;
        DateTime? mtime;
        if (ent['server_modified'] != null) {
          try {
            mtime = DateTime.parse(ent['server_modified'] as String);
          } catch (_) {}
        }
        items.add(
          BackupFileItem(
            href: Uri.parse(pathDisplay),
            displayName: name,
            size: size,
            lastModified: mtime,
          ),
        );
      }
    }
    return items;
  }

  /// Downloads a Dropbox backup into a uniquely named temp file.
  ///
  /// The caller owns the returned file and must delete it (for example in a
  /// `finally` block). No download is repeated on password retries.
  Future<File> downloadDropboxBackupToTemp(
    DropboxConfig cfg,
    BackupFileItem item,
  ) async {
    final active = await _ensureDropboxConfig(cfg);
    return _downloadDropboxBackup(active, item);
  }

  Future<File> _downloadDropboxBackup(
    DropboxConfig active,
    BackupFileItem item,
  ) async {
    if (!active.isConnected) throw Exception('Dropbox未連結');

    final uri = Uri.https('content.dropboxapi.com', '/2/files/download');
    final res = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer ${active.accessToken}',
            'Dropbox-API-Arg': _escapeDropboxHeaderJson({
              'path': item.href.toString(),
            }),
          },
        )
        .timeout(const Duration(minutes: 5));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Dropbox 下載失敗 (${res.statusCode}): ${res.body}');
    }

    return _writeRestoreTempFile(item.displayName, res.bodyBytes);
  }

  /// Convenience wrapper: download once, restore, then always delete the temp
  /// file. Callers that prompt for a password should use
  /// [downloadDropboxBackupToTemp] and restore from the downloaded file instead
  /// so a retry does not download the archive again.
  Future<ChatRestoreResult> restoreFromDropbox(
    DropboxConfig cfg,
    BackupFileItem item, {
    RestoreMode mode = RestoreMode.overwrite,
    String? backupPassword,
  }) async {
    final active = await _ensureDropboxConfig(cfg);
    final file = await _downloadDropboxBackup(active, item);
    try {
      return await _restoreFromBackupFile(
        file,
        WebDavConfig(
          includeChats: active.includeChats,
          includeFiles: active.includeFiles,
        ),
        mode: mode,
        backupPassword: backupPassword,
      );
    } finally {
      try {
        await file.delete();
      } catch (error) {
        FlutterLogger.log(
          'Backup temp file cleanup failed: $error',
          tag: 'backup',
        );
      }
    }
  }

  Future<void> deleteDropboxBackupFile(
    DropboxConfig cfg,
    BackupFileItem item,
  ) async {
    final active = await _ensureDropboxConfig(cfg);
    if (!active.isConnected) throw Exception('Dropbox未連結');

    final uri = Uri.https('api.dropboxapi.com', '/2/files/delete_v2');
    final res = await http
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer ${active.accessToken}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'path': item.href.toString()}),
        )
        .timeout(const Duration(seconds: 30));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Dropbox 刪除失敗 (${res.statusCode}): ${res.body}');
    }
  }

  // ===== WebDAV helpers =====
  Uri _collectionUri(WebDavConfig cfg) {
    String base = cfg.url.trim();
    if (base.endsWith('/')) base = base.substring(0, base.length - 1);
    String pathPart = cfg.path.trim();
    if (pathPart.isNotEmpty) {
      pathPart = '/${pathPart.replaceAll(RegExp(r'^/+'), '')}';
    }
    // Ensure trailing slash for collection
    final full = '$base$pathPart/';
    return Uri.parse(full);
  }

  Uri _fileUri(WebDavConfig cfg, String childName) {
    final base = _collectionUri(cfg).toString();
    final child = childName.replaceAll(RegExp(r'^/+'), '');
    return Uri.parse('$base$child');
  }

  Map<String, String> _authHeaders(WebDavConfig cfg) {
    if (cfg.username.trim().isEmpty) return {};
    final token = base64Encode(utf8.encode('${cfg.username}:${cfg.password}'));
    return {'Authorization': 'Basic $token'};
  }

  Future<void> _ensureCollection(WebDavConfig cfg) async {
    final client = http.Client();
    try {
      // Ensure each segment exists
      final url = cfg.url.trim().replaceAll(RegExp(r'/+$'), '');
      final segments = cfg.path
          .split('/')
          .where((s) => s.trim().isNotEmpty)
          .toList();
      String acc = url;
      for (final seg in segments) {
        acc = acc + '/' + seg;
        // PROPFIND depth 0 on this collection (with trailing slash)
        final u = Uri.parse(acc + '/');
        final req = http.Request('PROPFIND', u);
        req.headers.addAll({
          'Depth': '0',
          'Content-Type': 'application/xml; charset=utf-8',
          ..._authHeaders(cfg),
        });
        req.body = '<?xml version="1.0" encoding="utf-8" ?><d:propfind xmlns:d="DAV:"><d:prop><d:displayname/></d:prop></d:propfind>';
        final res = await client.send(req).then(http.Response.fromStream);
        if (res.statusCode == 404) {
          // create this level
          final mk = await client
              .send(http.Request('MKCOL', u)..headers.addAll(_authHeaders(cfg)))
              .then(http.Response.fromStream);
          if (mk.statusCode != 201 &&
              mk.statusCode != 200 &&
              mk.statusCode != 405) {
            throw Exception('MKCOL failed at $u: ${mk.statusCode}');
          }
        } else if (res.statusCode == 401) {
          throw Exception('Unauthorized');
        } else if (!(res.statusCode >= 200 && res.statusCode < 400)) {
          // Some servers return 207 Multi-Status; accept 2xx/3xx/207
          if (res.statusCode != 207) {
            throw Exception('PROPFIND error at $u: ${res.statusCode}');
          }
        }
      }
    } finally {
      client.close();
    }
  }

  // ===== Public APIs =====
  Future<void> testWebdav(WebDavConfig cfg) async {
    final uri = _collectionUri(cfg);
    final req = http.Request('PROPFIND', uri);
    req.headers.addAll({
      'Depth': '1',
      'Content-Type': 'application/xml; charset=utf-8',
      ..._authHeaders(cfg),
    });
    req.body =
        '<?xml version="1.0" encoding="utf-8" ?>\n'
        '<d:propfind xmlns:d="DAV:">\n'
        '  <d:prop>\n'
        '    <d:displayname/>\n'
        '  </d:prop>\n'
        '</d:propfind>';
    final res = await http.Client().send(req).then(http.Response.fromStream);
    if (res.statusCode != 207 &&
        (res.statusCode < 200 || res.statusCode >= 300)) {
      throw Exception('WebDAV test failed: ${res.statusCode}');
    }
  }

  Future<File> prepareBackupFile(WebDavConfig cfg, {String? password}) async {
    final tmp = await getTemporaryDirectory();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final outFile = File(p.join(tmp.path, 'omnichat_backup_$timestamp.zip'));
    if (await outFile.exists()) await outFile.delete();

    final zip = ZipFileEncoder();
    File? chatsFile;
    var zipClosed = false;
    try {
      zip.create(outFile.path);

      // settings.json is small enough to keep in memory. With a backup
      // password the whole settings payload (provider keys, WebDAV/Dropbox
      // credentials, ...) is encrypted into settings.enc.json instead.
      final settingsJson = await _exportSettingsJson();
      final encryptSettings = password != null && password.isNotEmpty;
      final String settingsEntry;
      final List<int> settingsBytes;
      if (encryptSettings) {
        settingsEntry = BackupCipher.encryptedSettingsEntry;
        settingsBytes = await BackupCipher.encryptSettingsAsync(
          settingsJson,
          password,
        );
      } else {
        settingsEntry = BackupCipher.plainSettingsEntry;
        settingsBytes = utf8.encode(settingsJson);
      }
      zip.addArchiveFile(
        ArchiveFile(settingsEntry, settingsBytes.length, settingsBytes),
      );

      Set<String> attachmentRefs = const <String>{};
      // chats.json is streamed to a temp file first. Building one enormous
      // String and then one Uint8List doubles peak memory for large histories.
      if (cfg.includeChats) {
        final export = await _exportChatsJsonFile();
        chatsFile = export.file;
        attachmentRefs = export.attachmentRefs;
        await zip.addFile(chatsFile, 'chats.json');
      }

      // files under upload/, images/, and avatars/. The manifest is built
      // first so the attachment preflight (plan §3 Phase 2) can verify every
      // chat-referenced file before anything is added to the zip. addFile
      // streams each file; await it so close() cannot race the
      // InputFileStream.
      if (cfg.includeFiles) {
        final manifest = await _buildBackupFileManifest();
        if (cfg.includeChats && attachmentRefs.isNotEmpty) {
          final preflight = BackupFilePreflight.classify(
            references: attachmentRefs,
            manifest: manifest.map((entry) => entry.$1.path),
            roots: <String>[
              (await _getUploadDir()).path,
              (await _getImagesDir()).path,
              (await _getAvatarsDir()).path,
            ],
          );
          if (!preflight.ok) {
            throw BackupPreflightException(
              preflight.missingFiles,
              preflight.notBackedUpPaths,
            );
          }
          if (preflight.notBackedUpPaths.isNotEmpty) {
            FlutterLogger.log(
              'Backup preflight: ${preflight.notBackedUpPaths.length} '
              'referenced path(s) live outside the backup scope '
              '(upload/, images/, avatars/) and are not backed up by design.',
              tag: 'backup',
            );
          }
        }
        for (final (file, name) in manifest) {
          await zip.addFile(file, name);
        }
      }

      await zip.close();
      zipClosed = true;
      return outFile;
    } catch (_) {
      if (!zipClosed) {
        try {
          await zip.close();
        } catch (_) {}
      }
      try {
        if (await outFile.exists()) await outFile.delete();
      } catch (_) {}
      rethrow;
    } finally {
      if (chatsFile != null) {
        try {
          if (await chatsFile.exists()) await chatsFile.delete();
        } catch (_) {}
      }
    }
  }

  Future<void> backupToWebDav(WebDavConfig cfg, {String? password}) async {
    final file = await prepareBackupFile(cfg, password: password);
    try {
      await _ensureCollection(cfg);
      final target = _fileUri(cfg, p.basename(file.path));

      // Stream the zip instead of reading it into one Uint8List. The server gets
      // a Content-Length so WebDAV can reject incomplete uploads.
      final req = http.StreamedRequest('PUT', target);
      req.headers.addAll({
        'content-type': 'application/zip',
        ..._authHeaders(cfg),
      });
      req.contentLength = await file.length();
      // Start send() first so the request sink has a consumer; addStream then
      // applies backpressure instead of buffering the whole zip in memory.
      final responseFuture = req.send();
      final uploadFuture = _streamFileToRequest(file, req);
      try {
        final streamedRes = await responseFuture.timeout(
          const Duration(minutes: 30),
        );
        final res = await http.Response.fromStream(streamedRes);
        await uploadFuture;
        if (res.statusCode < 200 || res.statusCode >= 300) {
          throw Exception('Upload failed: ${res.statusCode}: ${res.body}');
        }
      } catch (_) {
        await _settleUpload(uploadFuture);
        rethrow;
      }
    } finally {
      try {
        await file.delete();
      } catch (error) {
        FlutterLogger.log(
          'Backup temp file cleanup failed: $error',
          tag: 'backup',
        );
      }
    }
  }

  /// Streams [file] into a request body with backpressure. The request must
  /// already be sent/being consumed; [StreamSink.addStream] pauses the file
  /// stream when the network consumer is slow.
  Future<void> _streamFileToRequest(File file, http.StreamedRequest req) async {
    try {
      await req.sink.addStream(file.openRead());
    } finally {
      try {
        await req.sink.close();
      } catch (_) {}
    }
  }

  /// Waits for a streaming upload to stop reading the temp file before the
  /// caller deletes it: Windows keeps the file locked while a stream is still
  /// active. A stalled upload must not block cleanup forever.
  Future<void> _settleUpload(Future<void> uploadFuture) async {
    try {
      await uploadFuture.timeout(const Duration(seconds: 10));
    } on TimeoutException {
      FlutterLogger.log(
        'Upload stream did not settle within 10s; temp cleanup may fail.',
        tag: 'backup',
      );
    } catch (_) {}
  }

  Future<List<BackupFileItem>> listBackupFiles(WebDavConfig cfg) async {
    await _ensureCollection(cfg);
    final uri = _collectionUri(cfg);
    final req = http.Request('PROPFIND', uri);
    req.headers.addAll({
      'Depth': '1',
      'Content-Type': 'application/xml; charset=utf-8',
      ..._authHeaders(cfg),
    });
    req.body =
        '<?xml version="1.0" encoding="utf-8" ?>\n'
        '<d:propfind xmlns:d="DAV:">\n'
        '  <d:prop>\n'
        '    <d:displayname/>\n'
        '    <d:getcontentlength/>\n'
        '    <d:getlastmodified/>\n'
        '  </d:prop>\n'
        '</d:propfind>';
    final res = await http.Client().send(req).then(http.Response.fromStream);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('PROPFIND failed: ${res.statusCode}');
    }
    final doc = XmlDocument.parse(res.body);
    final items = <BackupFileItem>[];
    final baseStr = uri.toString();
    for (final resp in doc.findAllElements('response', namespace: '*')) {
      final href = resp.getElement('href', namespace: '*')?.innerText ?? '';
      if (href.isEmpty) continue;
      // Skip the collection itself
      final abs = Uri.parse(href).isAbsolute
          ? Uri.parse(href).toString()
          : uri.resolve(href).toString();
      if (abs == baseStr) continue;
      final disp = resp
          .findAllElements('displayname', namespace: '*')
          .map((e) => e.innerText)
          .toList();
      final sizeStr = resp
          .findAllElements('getcontentlength', namespace: '*')
          .map((e) => e.innerText)
          .cast<String>()
          .toList();
      final mtimeStr = resp
          .findAllElements('getlastmodified', namespace: '*')
          .map((e) => e.innerText)
          .cast<String>()
          .toList();
      final size = (sizeStr.isNotEmpty) ? int.tryParse(sizeStr.first) ?? 0 : 0;
      DateTime? mtime;
      if (mtimeStr.isNotEmpty) {
        try {
          mtime = DateTime.parse(mtimeStr.first);
        } catch (_) {}
      }
      final name = (disp.isNotEmpty && disp.first.trim().isNotEmpty)
          ? disp.first.trim()
          : Uri.parse(href).pathSegments.last;

      // If mtime is null, try to extract from filename (format: omnichat_backup_2025-01-19T12-34-56.123456.zip)
      if (mtime == null) {
        final match = RegExp(
          r'(?:omnichat|kelivo)_backup_(\d{4}-\d{2}-\d{2}T\d{2}-\d{2}-\d{2}\.\d+)\.zip',
        ).firstMatch(name);
        if (match != null) {
          try {
            // Replace hyphens in time part back to colons
            final timestamp = match
                .group(1)!
                .replaceAll(
                  RegExp(r'T(\d{2})-(\d{2})-(\d{2})'),
                  'T\$1:\$2:\$3',
                );
            mtime = DateTime.parse(timestamp);
          } catch (_) {}
        }
      }

      // Skip directories
      if (abs.endsWith('/')) continue;
      final fullHref = Uri.parse(abs);
      items.add(
        BackupFileItem(
          href: fullHref,
          displayName: name,
          size: size,
          lastModified: mtime,
        ),
      );
    }
    items.sort(
      (a, b) => (b.lastModified ?? DateTime(0)).compareTo(
        a.lastModified ?? DateTime(0),
      ),
    );
    return items;
  }

  /// Downloads a WebDAV backup into a uniquely named temp file.
  ///
  /// The caller owns the returned file and must delete it (for example in a
  /// `finally` block). No download is repeated on password retries.
  Future<File> downloadWebDavBackupToTemp(
    WebDavConfig cfg,
    BackupFileItem item,
  ) async {
    final res = await http.get(item.href, headers: _authHeaders(cfg));
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Download failed: ${res.statusCode}');
    }
    return _writeRestoreTempFile(item.displayName, res.bodyBytes);
  }

  /// Normalizes an archive entry name to path segments for safe extraction
  /// (forward slashes, no empty, `.` or `..` segments).
  static List<String> _normalizedEntryParts(String name) {
    return name
        .replaceAll('\\', '/')
        .split('/')
        .where((seg) => seg.isNotEmpty && seg != '.' && seg != '..')
        .toList();
  }

  /// Writes a downloaded backup to a unique temp path so two restores in the
  /// same second cannot overwrite each other. The `backup_restore_` prefix is
  /// distinct from the `restore_` extraction directories created by the
  /// legacy merge path.
  Future<File> _writeRestoreTempFile(
    String displayName,
    List<int> bytes,
  ) async {
    final tmpDir = await getTemporaryDirectory();
    final base = p.basename(displayName).trim();
    final safeName = base.isEmpty ? 'backup.zip' : base;
    final file = File(
      p.join(
        tmpDir.path,
        'backup_restore_${DateTime.now().microsecondsSinceEpoch}_$safeName',
      ),
    );
    await file.writeAsBytes(bytes);
    return file;
  }

  /// Convenience wrapper: download once, restore, then always delete the temp
  /// file. Callers that prompt for a password should use
  /// [downloadWebDavBackupToTemp] and restore from the downloaded file instead
  /// so a retry does not download the archive again.
  Future<ChatRestoreResult> restoreFromWebDav(
    WebDavConfig cfg,
    BackupFileItem item, {
    RestoreMode mode = RestoreMode.overwrite,
    String? backupPassword,
  }) async {
    final file = await downloadWebDavBackupToTemp(cfg, item);
    try {
      return await _restoreFromBackupFile(
        file,
        cfg,
        mode: mode,
        backupPassword: backupPassword,
      );
    } finally {
      try {
        await file.delete();
      } catch (error) {
        FlutterLogger.log(
          'Backup temp file cleanup failed: $error',
          tag: 'backup',
        );
      }
    }
  }

  Future<void> deleteWebDavBackupFile(
    WebDavConfig cfg,
    BackupFileItem item,
  ) async {
    final req = http.Request('DELETE', item.href);
    req.headers.addAll(_authHeaders(cfg));
    final res = await http.Client().send(req).then(http.Response.fromStream);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Delete failed: ${res.statusCode}');
    }
  }

  Future<File> exportToFile(WebDavConfig cfg, {String? password}) =>
      prepareBackupFile(cfg, password: password);

  Future<ChatRestoreResult> restoreFromLocalFile(
    File file,
    WebDavConfig cfg, {
    RestoreMode mode = RestoreMode.overwrite,
    bool restoreSettings = true,
    String? backupPassword,
    @visibleForTesting
    int maxSettingsEntryBytes = BackupCipher.maxSettingsEntryBytes,
  }) async {
    if (!await file.exists()) throw Exception('备份文件不存在');
    return _restoreFromBackupFile(
      file,
      cfg,
      mode: mode,
      restoreSettings: restoreSettings,
      backupPassword: backupPassword,
      maxSettingsEntryBytes: maxSettingsEntryBytes,
    );
  }

  // ===== Internal helpers =====
  Future<Directory> _getUploadDir() async {
    return await AppDirectories.getUploadDirectory();
  }

  Future<Directory> _getImagesDir() async {
    return await AppDirectories.getImagesDirectory();
  }

  Future<Directory> _getAvatarsDir() async {
    return await AppDirectories.getAvatarsDirectory();
  }

  Future<String> _exportSettingsJson() async {
    final prefs = await SharedPreferencesAsync.instance;
    final map = await prefs.snapshot();
    return jsonEncode(map);
  }

  /// Every file that will be added to the backup zip under upload/, avatars/
  /// and images/, in the same order as before (plan §3 Phase 2).
  Future<List<(File, String)>> _buildBackupFileManifest() async {
    final sections = <(Future<Directory> Function(), String)>[
      (_getUploadDir, 'upload'),
      (_getAvatarsDir, 'avatars'),
      (_getImagesDir, 'images'),
    ];
    final manifest = <(File, String)>[];
    for (final (dirGetter, name) in sections) {
      final dir = await dirGetter();
      if (!await dir.exists()) continue;
      final entries = dir.listSync(recursive: true, followLinks: false);
      for (final ent in entries) {
        if (ent is! File) continue;
        final rel = p.relative(ent.path, from: dir.path);
        final relPosix = rel.replaceAll('\\', '/');
        manifest.add((ent, '$name/$relPosix'));
      }
    }
    return manifest;
  }

  /// Streams the v3 chats shape into a temp file.
  ///
  /// Messages, tool events, and file records are emitted one entry at a time;
  /// only the small workspace/signature maps are assembled in memory. The
  /// caller adds the file to the zip and deletes it. The JSON shape and merge
  /// semantics are unchanged from the previous eager exporter. The local
  /// attachment references (message content markers and file record paths)
  /// are collected for the backup attachment preflight (plan §3 Phase 2).
  Future<({File file, Set<String> attachmentRefs})>
  _exportChatsJsonFile() async {
    if (!chatService.initialized) {
      await chatService.init();
    }
    // Backups legitimately read every message/tool body. The SQLite facade
    // loads tool events per conversation, so preload them all before the
    // synchronous export loop.
    await chatService.ensureAllConversationsLoaded();
    final conversations = chatService.getAllConversations();
    final messagesByConversation = <String, List<ChatMessage>>{
      for (final c in conversations) c.id: chatService.getMessages(c.id),
    };
    final attachmentRefs = <String>{};
    for (final messages in messagesByConversation.values) {
      for (final message in messages) {
        BackupFilePreflight.collectFromContent(message.content, attachmentRefs);
      }
    }
    final workspaces = <String, String>{};
    final workspaceBindings = <String, Map<String, dynamic>>{};
    for (final c in conversations) {
      final config = chatService.getConversationWorkspaceConfig(c.id);
      if (config != null && config.mode != WorkspaceMode.inheritProject) {
        workspaceBindings[c.id] = config.toJson();
        if (config.mode == WorkspaceMode.custom && config.path != null) {
          workspaces[c.id] = config.path!;
        }
      }
    }

    final videoGenerations = <String, Map<String, dynamic>>{};
    for (final c in conversations) {
      final list = messagesByConversation[c.id] ?? const <ChatMessage>[];
      final byId = <String, ChatMessage>{for (final m in list) m.id: m};
      List<dynamic> parts;
      try {
        parts = await chatService.videoGenerationPartsForConversation(c.id);
      } catch (_) {
        continue;
      }
      for (final part in parts) {
        final messageId = part.messageId as String;
        final assistant = byId[messageId];
        if (assistant == null || assistant.role != 'assistant') continue;
        final entry = normalizeVideoGenerationBackupEntry(
          messageId: messageId,
          raw: <String, dynamic>{
            'status': part.status,
            'argumentsJson': part.argumentsJson,
            'metadataJson': part.metadataJson,
            'content': part.content,
            'createdAtMs': part.createdAtMs,
            'updatedAtMs': part.updatedAtMs,
          },
        );
        if (entry == null) continue;
        final userId = userMessageIdOfVideoEntry(entry);
        final user = byId[userId];
        if (user == null || user.role != 'user') continue;
        videoGenerations[messageId] = entry;
      }
    }

    final tmp = await getTemporaryDirectory();
    final output = File(
      p.join(
        tmp.path,
        'omnichat_chats_${DateTime.now().microsecondsSinceEpoch}.json',
      ),
    );
    final sink = output.openWrite();
    try {
      sink.write('{"version":3,"conversations":');
      _writeJsonList(sink, conversations.map((c) => c.toJson()));
      sink.write(',"messages":');
      _writeJsonList(
        sink,
        conversations
            .expand((c) => messagesByConversation[c.id] ?? const [])
            .map((m) => m.toJson()),
      );
      sink.write(',"toolEvents":');
      _writeJsonMap(
        sink,
        _toolEventEntries(conversations, messagesByConversation),
      );
      sink.write(',"answerReviews":');
      _writeJsonMap(
        sink,
        _answerReviewEntries(conversations, messagesByConversation),
      );
      sink.write(',"videoGenerations":');
      _writeJsonMap(
        sink,
        videoGenerations.entries.map(
          (entry) => MapEntry<String, Object?>(entry.key, entry.value),
        ),
      );
      sink.write(',"geminiThoughtSigs":');
      _writeJsonMap(
        sink,
        _signatureEntries(conversations, messagesByConversation),
      );
      sink.write(',"workspaces":');
      sink.write(jsonEncode(workspaces));
      sink.write(',"workspaceBindings":');
      sink.write(jsonEncode(workspaceBindings));
      sink.write(',"fileRecords":');
      _writeJsonMap(
        sink,
        _fileRecordEntries(
          conversations,
          messagesByConversation,
          attachmentRefs,
        ),
      );
      sink.write(',"contextCheckpoints":');
      _writeJsonList(
        sink,
        conversations.expand(
          (c) => chatService
              .getContextCheckpoints(c.id)
              .map((checkpoint) => checkpoint.toJson()),
        ),
      );
      sink.write('}');
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      try {
        if (await output.exists()) await output.delete();
      } catch (_) {}
      rethrow;
    }
    try {
      await sink.close();
    } catch (_) {
      try {
        if (await output.exists()) await output.delete();
      } catch (_) {}
      rethrow;
    }
    return (file: output, attachmentRefs: attachmentRefs);
  }

  void _writeJsonList(StringSink sink, Iterable<Object?> values) {
    sink.write('[');
    var first = true;
    for (final value in values) {
      if (!first) sink.write(',');
      first = false;
      sink.write(jsonEncode(value));
    }
    sink.write(']');
  }

  Iterable<MapEntry<String, Object?>> _toolEventEntries(
    List<Conversation> conversations,
    Map<String, List<ChatMessage>> messagesByConversation,
  ) sync* {
    for (final c in conversations) {
      for (final m in messagesByConversation[c.id] ?? const <ChatMessage>[]) {
        if (m.role != 'assistant') continue;
        final events = chatService.getToolEvents(m.id);
        if (events.isEmpty) continue;
        yield MapEntry<String, Object?>(m.id, events);
      }
    }
  }

  Iterable<MapEntry<String, Object?>> _answerReviewEntries(
    List<Conversation> conversations,
    Map<String, List<ChatMessage>> messagesByConversation,
  ) sync* {
    for (final c in conversations) {
      for (final m in messagesByConversation[c.id] ?? const <ChatMessage>[]) {
        if (m.role != 'assistant') continue;
        final record = chatService.getAnswerReview(m.id);
        if (record == null) continue;
        yield MapEntry<String, Object?>(m.id, <String, Object?>{
          'report': record.report.toJson(),
          'draft': record.draft,
          'status': record.status,
        });
      }
    }
  }

  Iterable<MapEntry<String, Object?>> _signatureEntries(
    List<Conversation> conversations,
    Map<String, List<ChatMessage>> messagesByConversation,
  ) sync* {
    for (final c in conversations) {
      for (final m in messagesByConversation[c.id] ?? const <ChatMessage>[]) {
        if (m.role != 'assistant') continue;
        final signature = chatService.getGeminiThoughtSignature(m.id);
        if (signature == null || signature.isEmpty) continue;
        yield MapEntry<String, Object?>(m.id, signature);
      }
    }
  }

  Iterable<MapEntry<String, Object?>> _fileRecordEntries(
    List<Conversation> conversations,
    Map<String, List<ChatMessage>> messagesByConversation,
    Set<String> attachmentRefs,
  ) sync* {
    for (final c in conversations) {
      for (final m in messagesByConversation[c.id] ?? const <ChatMessage>[]) {
        final records = chatService.getMessageFileRecords(m.id);
        if (records.isEmpty) continue;
        for (final record in records) {
          attachmentRefs.add(record.path);
        }
        yield MapEntry<String, Object?>(
          m.id,
          records.map((record) => record.toJson()).toList(growable: false),
        );
      }
    }
  }

  void _writeJsonMap(
    StringSink sink,
    Iterable<MapEntry<String, Object?>> entries,
  ) {
    sink.write('{');
    var first = true;
    for (final entry in entries) {
      if (!first) sink.write(',');
      first = false;
      sink.write(jsonEncode(entry.key));
      sink.write(':');
      sink.write(jsonEncode(entry.value));
    }
    sink.write('}');
  }

  Future<ChatRestoreResult> _restoreFromBackupFile(
    File file,
    WebDavConfig cfg, {
    RestoreMode mode = RestoreMode.overwrite,
    bool restoreSettings = true,
    String? backupPassword,
    @visibleForTesting
    int maxSettingsEntryBytes = BackupCipher.maxSettingsEntryBytes,
  }) async {
    // Overwrite restores run through the transactional staging/publish path:
    // nothing in the live database or attachment directories is cleared
    // before the new database is committed and verified. Merge keeps its
    // non-destructive merge semantics below, but errors are not swallowed.
    if (mode == RestoreMode.overwrite &&
        cfg.includeChats &&
        await ChatBackupRestorer.containsChats(file)) {
      // Stop active video jobs before the live database family is swapped so
      // no background poll can write into the replaced rows.
      try {
        await VideoJobManager.active?.cancelAll();
      } catch (_) {}
      final result = await chatService.restoreChatBackup(
        file,
        includeFiles: cfg.includeFiles,
        restoreSettings: restoreSettings,
        backupPassword: backupPassword,
      );
      try {
        final refs = await chatService.referencedVideoPaths();
        await GeneratedVideoStore().sweepOrphans(refs);
      } catch (_) {}
      return result;
    }

    // Counts describe what this legacy path actually applied: in merge mode a
    // pre-existing conversation counts when it received new messages.
    // settingsApplied is true because any settings failure throws above.
    var restoredConversations = 0;
    var restoredMessages = 0;
    var filesRestored = false;

    // Extract to temp
    final tmp = await getTemporaryDirectory();
    final extractDir = Directory(
      p.join(tmp.path, 'restore_${DateTime.now().microsecondsSinceEpoch}'),
    );
    await extractDir.create(recursive: true);
    try {
      final bytes = await file.readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final parts = _normalizedEntryParts(entry.name);
        if (parts.length != 1) continue;
        // Check the header-declared size before decompressing the settings
        // entry. This blocks corrupted archives from allocating huge buffers
        // up front; it is a guard, not a full zip-bomb defense. It applies
        // even when restoreSettings is false because the extraction loop
        // below still decompresses every archive entry into memory.
        if (parts.single == BackupCipher.encryptedSettingsEntry &&
            entry.size > maxSettingsEntryBytes) {
          throw const BackupEncryptionFormatException(
            'settings entry is too large',
          );
        }
        if (parts.single == BackupCipher.plainSettingsEntry &&
            entry.size > maxSettingsEntryBytes) {
          throw const ChatRestoreException(
            'parse',
            'settings entry is too large',
          );
        }
      }
      for (final entry in archive) {
        // Normalize entry name to use forward slashes and remove traversal
        final parts = _normalizedEntryParts(entry.name);
        final outPath = p.joinAll([extractDir.path, ...parts]);
        if (entry.isFile) {
          final outFile = File(outPath)..createSync(recursive: true);
          outFile.writeAsBytesSync(entry.content as List<int>);
        } else {
          Directory(outPath).createSync(recursive: true);
        }
      }

      // Restore settings. Encrypted backups carry settings.enc.json instead of
      // settings.json (see BackupCipher); plaintext backups keep working.
      final settingsFile = File(
        p.join(extractDir.path, BackupCipher.plainSettingsEntry),
      );
      final encryptedSettingsFile = File(
        p.join(extractDir.path, BackupCipher.encryptedSettingsEntry),
      );
      final hasEncryptedSettings = await encryptedSettingsFile.exists();
      if (restoreSettings &&
          (hasEncryptedSettings || await settingsFile.exists())) {
        try {
          final Map<String, dynamic> map;
          if (hasEncryptedSettings) {
            map = await BackupCipher.decodeSettingsEntryAsync(
              await encryptedSettingsFile.readAsBytes(),
              encrypted: true,
              password: backupPassword,
            );
          } else {
            map = await BackupCipher.decodeSettingsEntryAsync(
              await settingsFile.readAsBytes(),
              encrypted: false,
              password: backupPassword,
            );
          }
          final prefs = await SharedPreferencesAsync.instance;
          if (mode == RestoreMode.overwrite) {
            // For overwrite mode, restore all settings
            await prefs.restore(map);
          } else {
            // For merge mode, intelligently merge settings
            final existing = await prefs.snapshot();

            // Keys that should be merged as JSON arrays/objects
            const mergeableKeys = {
              'assistants_v1', // Assistant configurations
              'provider_configs_v1', // Provider configurations
              'pinned_models_v1', // Pinned models list
              'providers_order_v1', // Provider order list
              'search_services_v1', // Search services configuration
              'assistant_tags_v1', // Ordered tag list [{id,name}]
              'assistant_tag_map_v1', // assistantId -> tagId
              'assistant_tag_collapsed_v1', // tagId -> bool
              'memory_entries_v2', // typed long-term memory entries
            };

            for (final entry in map.entries) {
              final key = entry.key;
              final newValue = entry.value;

              if (mergeableKeys.contains(key)) {
                // Special handling for mergeable configurations
                if (key == 'assistants_v1' && existing.containsKey(key)) {
                  // Merge assistants by ID with field-level rules.
                  // Preserve local avatar if already set to avoid clearing/overwriting.
                  try {
                    final existingAssistants =
                        jsonDecode(existing[key] as String) as List;
                    final newAssistants =
                        jsonDecode(newValue as String) as List;
                    final assistantMap = <String, Map<String, dynamic>>{};

                    // Seed map with existing assistants
                    for (final a in existingAssistants) {
                      if (a is Map && a.containsKey('id')) {
                        // Store as mutable map<String, dynamic>
                        assistantMap[a['id'].toString()] =
                            Map<String, dynamic>.from(a);
                      }
                    }

                    // Merge with imported assistants
                    for (final a in newAssistants) {
                      if (a is Map && a.containsKey('id')) {
                        final id = a['id'].toString();
                        final incoming = Map<String, dynamic>.from(a);

                        if (!assistantMap.containsKey(id)) {
                          // New assistant entirely
                          assistantMap[id] = incoming;
                          continue;
                        }

                        final local = assistantMap[id]!;

                        // Start with default behavior: imported values override
                        final merged = <String, dynamic>{...local, ...incoming};

                        // Special rule: do not override existing non-empty avatar
                        final localAvatar = (local['avatar'] ?? '').toString();
                        final incomingAvatar = (incoming['avatar'] ?? '');
                        if (localAvatar.trim().isNotEmpty) {
                          // Keep local avatar regardless of imported value
                          merged['avatar'] = localAvatar;
                        } else {
                          // Only take imported avatar if present (non-empty)
                          final s = incomingAvatar is String
                              ? incomingAvatar
                              : incomingAvatar?.toString();
                          if (s == null || s.trim().isEmpty) {
                            merged['avatar'] = null;
                          } else {
                            merged['avatar'] = s;
                          }
                        }

                        // Special rule: do not override existing non-empty background
                        final localBg = (local['background'] ?? '').toString();
                        final incomingBg = (incoming['background'] ?? '');
                        if (localBg.trim().isNotEmpty) {
                          // Keep local background regardless of imported value
                          merged['background'] = localBg;
                        } else {
                          // Only take imported background if present (non-empty)
                          final sb = incomingBg is String
                              ? incomingBg
                              : incomingBg?.toString();
                          if (sb == null || sb.trim().isEmpty) {
                            merged['background'] = null;
                          } else {
                            merged['background'] = sb;
                          }
                        }

                        assistantMap[id] = merged;
                      }
                    }

                    final mergedAssistants = assistantMap.values.toList();
                    await prefs.restoreSingle(
                      key,
                      jsonEncode(mergedAssistants),
                    );
                  } catch (e) {
                    // If merge fails, keep existing
                  }
                } else if (key == 'provider_configs_v1' &&
                    existing.containsKey(key)) {
                  // Merge provider configs: combine both maps
                  try {
                    final existingConfigs = jsonDecode(
                      existing[key] as String,
                    ) as Map<String, dynamic>;
                    final newConfigs =
                        jsonDecode(newValue as String) as Map<String, dynamic>;

                    // Merge configs, new values override existing for same keys
                    final mergedConfigs = {...existingConfigs, ...newConfigs};
                    await prefs.restoreSingle(key, jsonEncode(mergedConfigs));
                  } catch (e) {
                    // If merge fails, keep existing
                  }
                } else if (key == 'pinned_models_v1' &&
                    existing.containsKey(key)) {
                  // Merge pinned models: combine and deduplicate
                  try {
                    final existingModels =
                        jsonDecode(existing[key] as String) as List;
                    final newModels = jsonDecode(newValue as String) as List;
                    final modelSet = <String>{};

                    // Add all models to set for deduplication
                    for (final model in existingModels) {
                      if (model is String) modelSet.add(model);
                    }
                    for (final model in newModels) {
                      if (model is String) modelSet.add(model);
                    }

                    await prefs.restoreSingle(
                      key,
                      jsonEncode(modelSet.toList()),
                    );
                  } catch (e) {
                    // If merge fails, keep existing
                  }
                } else if (key == 'memory_entries_v2') {
                  // Merge by (scope, assistantId, normalized content); on a
                  // conflict the newer updatedAt wins (M2-6).
                  try {
                    final merged = MemoryStore.mergePayloads(
                      existing[key] as String?,
                      newValue as String?,
                    );
                    await prefs.restoreSingle(key, merged);
                  } catch (_) {
                    // If merge fails, keep existing
                  }
                } else if (key == 'assistant_tags_v1') {
                  // Merge tag list by id; keep existing order, append new tags at end (incoming order)
                  try {
                    final existingStr = (existing[key] ?? '') as String?;
                    final newStr = (newValue ?? '') as String?;
                    final existingList =
                        (existingStr == null || existingStr.isEmpty)
                        ? <dynamic>[]
                        : (jsonDecode(existingStr) as List);
                    final newList = (newStr == null || newStr.isEmpty)
                        ? <dynamic>[]
                        : (jsonDecode(newStr) as List);

                    // Map existing by id and maintain order
                    final existingOrder = <String>[];
                    final tagById = <String, Map<String, dynamic>>{};
                    for (final e in existingList) {
                      if (e is Map && e['id'] != null) {
                        final id = e['id'].toString();
                        existingOrder.add(id);
                        tagById[id] = Map<String, dynamic>.from(e);
                      }
                    }
                    // Add new tags that don't exist yet
                    for (final e in newList) {
                      if (e is Map && e['id'] != null) {
                        final id = e['id'].toString();
                        if (!tagById.containsKey(id)) {
                          tagById[id] = Map<String, dynamic>.from(e);
                          existingOrder.add(id);
                        }
                      }
                    }
                    final merged = [for (final id in existingOrder) tagById[id]]
                        .whereType<Map<String, dynamic>>()
                        .toList();
                    await prefs.restoreSingle(key, jsonEncode(merged));
                  } catch (_) {
                    // If merge fails, fall back to existing (no action)
                  }
                } else if (key == 'assistant_tag_map_v1') {
                  // Merge assistant->tag mapping; prefer existing on conflicts
                  try {
                    final existingStr = (existing[key] ?? '') as String?;
                    final newStr = (newValue ?? '') as String?;
                    final existingMap =
                        (existingStr == null || existingStr.isEmpty)
                        ? <String, dynamic>{}
                        : (jsonDecode(existingStr) as Map<String, dynamic>);
                    final newMap = (newStr == null || newStr.isEmpty)
                        ? <String, dynamic>{}
                        : (jsonDecode(newStr) as Map<String, dynamic>);
                    final merged = <String, dynamic>{...newMap, ...existingMap};
                    await prefs.restoreSingle(key, jsonEncode(merged));
                  } catch (_) {}
                } else if (key == 'assistant_tag_collapsed_v1') {
                  // Merge collapse states; prefer existing on conflicts
                  try {
                    final existingStr = (existing[key] ?? '') as String?;
                    final newStr = (newValue ?? '') as String?;
                    final existingMap =
                        (existingStr == null || existingStr.isEmpty)
                        ? <String, dynamic>{}
                        : (jsonDecode(existingStr) as Map<String, dynamic>);
                    final newMap = (newStr == null || newStr.isEmpty)
                        ? <String, dynamic>{}
                        : (jsonDecode(newStr) as Map<String, dynamic>);
                    final merged = <String, dynamic>{...newMap, ...existingMap};
                    await prefs.restoreSingle(key, jsonEncode(merged));
                  } catch (_) {}
                } else if ((key == 'providers_order_v1' ||
                        key == 'search_services_v1') &&
                    existing.containsKey(key)) {
                  // For these lists, prefer the imported version if different
                  // This ensures new providers/services are properly ordered
                  await prefs.restoreSingle(key, newValue);
                } else {
                  // For new keys, add them
                  await prefs.restoreSingle(key, newValue);
                }
              } else if (!existing.containsKey(key)) {
                // For non-mergeable keys, only add if not existing
                await prefs.restoreSingle(key, newValue);
              }
              // Skip existing non-mergeable keys to preserve user preferences
            }
          }
        } on BackupPasswordRequiredException {
          rethrow;
        } on BackupWrongPasswordException {
          rethrow;
        } on BackupEncryptionFormatException {
          rethrow;
        } on ChatRestoreException {
          rethrow;
        } catch (error) {
          throw Exception('Settings restore failed: $error');
        }
        // The in-memory memory cache must not survive a restore.
        await MemoryStore.invalidateCache();
      }

      // Restore chats
      final chatsFile = File(p.join(extractDir.path, 'chats.json'));
      if (cfg.includeChats && await chatsFile.exists()) {
        try {
          final obj = jsonDecode(
            await chatsFile.readAsString(),
          ) as Map<String, dynamic>;
          final convs =
              (obj['conversations'] as List?)
                  ?.map(
                    (e) => Conversation.fromJson(
                      (e as Map).cast<String, dynamic>(),
                    ),
                  )
                  .toList() ??
              const <Conversation>[];
          final msgs =
              (obj['messages'] as List?)
                  ?.map(
                    (e) => ChatMessage.fromJson(
                      (e as Map).cast<String, dynamic>(),
                    ),
                  )
                  .toList() ??
              const <ChatMessage>[];
          final toolEvents =
              ((obj['toolEvents'] as Map?) ?? const <String, dynamic>{}).map(
                (k, v) => MapEntry(
                  k.toString(),
                  (v as List)
                      .cast<Map>()
                      .map((e) => e.cast<String, dynamic>())
                      .toList(),
                ),
              );
          final backupMessageIds = msgs.map((m) => m.id).toSet();
          final answerReviews = <String, Map<String, dynamic>>{};
          final rawAnswerReviews = obj['answerReviews'];
          if (rawAnswerReviews is Map) {
            for (final entry in rawAnswerReviews.entries) {
              final value = entry.value;
              if (value is! Map) continue;
              final map = value.cast<String, dynamic>();
              final rawReport = map['report'];
              if (rawReport is! Map) continue;
              answerReviews[entry.key.toString()] = <String, dynamic>{
                'report': rawReport.cast<String, dynamic>(),
                'draft': map['draft'],
                'status': map['status']?.toString() ?? kPartStatusCompleted,
              };
            }
          }
          final geminiThoughtSigs =
              ((obj['geminiThoughtSigs'] as Map?) ?? const <String, dynamic>{})
                  .map((k, v) => MapEntry(k.toString(), v.toString()));
          final workspaces = <String, String>{};
          final rawWorkspaces = obj['workspaces'];
          if (rawWorkspaces is Map) {
            for (final entry in rawWorkspaces.entries) {
              final path = entry.value?.toString().trim() ?? '';
              if (path.isNotEmpty) workspaces[entry.key.toString()] = path;
            }
          }
          final workspaceBindings = <String, WorkspaceConfig>{};
          final rawWorkspaceBindings = obj['workspaceBindings'];
          if (rawWorkspaceBindings is Map) {
            for (final entry in rawWorkspaceBindings.entries) {
              final config = WorkspaceConfig.fromJson(entry.value);
              if (config.mode != WorkspaceMode.inheritProject) {
                workspaceBindings[entry.key.toString()] = config;
              }
            }
          }
          for (final entry in workspaces.entries) {
            workspaceBindings.putIfAbsent(
              entry.key,
              () => WorkspaceConfig.custom(entry.value),
            );
          }
          final contextCheckpoints = <ContextCheckpoint>[];
          final rawContextCheckpoints = obj['contextCheckpoints'];
          if (rawContextCheckpoints is List) {
            for (final raw in rawContextCheckpoints) {
              if (raw is! Map) continue;
              try {
                final checkpoint = ContextCheckpoint.fromJson(
                  raw.cast<String, dynamic>(),
                );
                if (checkpoint.id.isNotEmpty &&
                    checkpoint.conversationId.isNotEmpty &&
                    checkpoint.summary.isNotEmpty) {
                  contextCheckpoints.add(checkpoint);
                }
              } catch (_) {}
            }
          }
          final fileRecords = <String, List<FileRecord>>{};
          final rawFileRecords = obj['fileRecords'];
          if (rawFileRecords is Map) {
            for (final entry in rawFileRecords.entries) {
              if (entry.value is! List) continue;
              final records = <FileRecord>[];
              for (final rawRecord in entry.value as List) {
                try {
                  if (rawRecord is Map) {
                    records.add(
                      FileRecord.fromJson(Map<String, dynamic>.from(rawRecord)),
                    );
                  }
                } catch (_) {}
              }
              if (records.isNotEmpty)
                fileRecords[entry.key.toString()] = records;
            }
          }
          final msgById = <String, ChatMessage>{for (final m in msgs) m.id: m};
          final videoGenerations = <String, Map<String, dynamic>>{};
          final invalidVideoAssistantIds = <String>{};
          final rawVideoGenerations = obj['videoGenerations'];
          if (rawVideoGenerations is Map) {
            final nowMs = DateTime.now().millisecondsSinceEpoch;
            for (final entry in rawVideoGenerations.entries) {
              final messageId = entry.key.toString();
              final assistant = msgById[messageId];
              if (assistant == null || assistant.role != 'assistant') continue;
              final normalized = normalizeVideoGenerationBackupEntry(
                messageId: messageId,
                raw: entry.value,
                nowMs: nowMs,
              );
              final userId = normalized == null
                  ? ''
                  : userMessageIdOfVideoEntry(normalized);
              final user = userId.isEmpty ? null : msgById[userId];
              if (normalized == null ||
                  user == null ||
                  user.role != 'user' ||
                  user.conversationId != assistant.conversationId) {
                invalidVideoAssistantIds.add(messageId);
                continue;
              }
              videoGenerations[messageId] = normalized;
            }
          }
          for (final id in invalidVideoAssistantIds) {
            final assistant = msgById[id];
            if (assistant == null) continue;
            if (assistant.content.trim().isNotEmpty) continue;
            if (toolEvents.containsKey(id) ||
                answerReviews.containsKey(id) ||
                geminiThoughtSigs.containsKey(id) ||
                fileRecords.containsKey(id)) {
              continue;
            }
            msgs.removeWhere((m) => m.id == id);
            backupMessageIds.remove(id);
            msgById.remove(id);
          }
          int? videoEntryInt(Object? raw) =>
              raw is num ? raw.toInt() : int.tryParse('${raw ?? ''}');

          if (mode == RestoreMode.overwrite) {
            // Clear rows only: a routine restore must not reset the database
            // installation or write the legacy-import-disabled sentinel. Local
            // uploads are only replaced by the file section below when the
            // archive actually contains an upload directory.
            try {
              await VideoJobManager.active?.cancelAll();
            } catch (_) {}
            await chatService.clearAllChatRows();
            final byConv = <String, List<ChatMessage>>{};
            for (final m in msgs) {
              (byConv[m.conversationId] ??= <ChatMessage>[]).add(m);
            }
            for (final c in convs) {
              final list = byConv[c.id] ?? const <ChatMessage>[];
              await chatService.restoreConversation(c, list);
              restoredConversations++;
              restoredMessages += list.length;
            }
            // Tool events
            for (final entry in toolEvents.entries) {
              await chatService.setToolEvents(entry.key, entry.value);
            }
            for (final entry in answerReviews.entries) {
              if (!backupMessageIds.contains(entry.key)) continue;
              final data = entry.value;
              try {
                await chatService.upsertAnswerReview(
                  messageId: entry.key,
                  report: AnswerReviewReport.fromJson(
                    data['report'] as Map<String, dynamic>,
                  ),
                  status: data['status'] as String? ?? kPartStatusCompleted,
                  draft: data['draft']?.toString(),
                );
              } catch (_) {}
            }
            for (final entry in videoGenerations.entries) {
              if (!backupMessageIds.contains(entry.key)) continue;
              final data = entry.value;
              try {
                await chatService.upsertVideoGenerationPart(
                  assistantMessageId: entry.key,
                  argumentsJson: data['argumentsJson']?.toString() ?? '{}',
                  metadataJson: data['metadataJson']?.toString() ?? '{}',
                  status: data['status']?.toString() ?? kPartStatusInterrupted,
                  content: data['content']?.toString(),
                  createdAtMs: videoEntryInt(data['createdAtMs']),
                  updatedAtMs: videoEntryInt(data['updatedAtMs']),
                );
              } catch (_) {}
            }
            for (final entry in geminiThoughtSigs.entries) {
              await chatService.setGeminiThoughtSignature(
                entry.key,
                entry.value,
              );
            }
            for (final entry in workspaceBindings.entries) {
              await chatService.setConversationWorkspaceConfig(
                entry.key,
                entry.value,
              );
            }
            for (final entry in fileRecords.entries) {
              for (final record in entry.value) {
                await chatService.addMessageFileRecord(entry.key, record);
              }
            }
            for (final checkpoint in contextCheckpoints) {
              await chatService.upsertContextCheckpoint(checkpoint);
            }
          } else {
            // Merge mode reads existing tool events synchronously below; the
            // SQLite facade loads them per conversation.
            await chatService.ensureAllConversationsLoaded();

            // Merge mode: Add only non-existing conversations and messages
            final existingConvs = chatService.getAllConversations();
            final existingConvIds = existingConvs.map((c) => c.id).toSet();

            // Create a map of message IDs to avoid duplicates
            final existingMsgIds = <String>{};
            for (final conv in existingConvs) {
              final messages = chatService.getMessages(conv.id);
              existingMsgIds.addAll(messages.map((m) => m.id));
            }

            // Group messages by conversation
            final byConv = <String, List<ChatMessage>>{};
            for (final m in msgs) {
              if (!existingMsgIds.contains(m.id)) {
                (byConv[m.conversationId] ??= <ChatMessage>[]).add(m);
              }
            }

            // Restore non-existing conversations and their messages
            for (final c in convs) {
              if (!existingConvIds.contains(c.id)) {
                final list = byConv[c.id] ?? const <ChatMessage>[];
                await chatService.restoreConversation(c, list);
                restoredConversations++;
                restoredMessages += list.length;
              } else if (byConv.containsKey(c.id)) {
                // Conversation exists but has new messages
                final newMessages = byConv[c.id]!;
                for (final msg in newMessages) {
                  await chatService.addMessageDirectly(c.id, msg);
                }
                restoredConversations++;
                restoredMessages += newMessages.length;
              }
            }

            // Merge tool events
            for (final entry in toolEvents.entries) {
              final existing = chatService.getToolEvents(entry.key);
              if (existing.isEmpty) {
                await chatService.setToolEvents(entry.key, entry.value);
              }
            }
            for (final entry in answerReviews.entries) {
              if (!backupMessageIds.contains(entry.key)) continue;
              if (chatService.getAnswerReview(entry.key) != null) continue;
              final data = entry.value;
              try {
                await chatService.upsertAnswerReview(
                  messageId: entry.key,
                  report: AnswerReviewReport.fromJson(
                    data['report'] as Map<String, dynamic>,
                  ),
                  status: data['status'] as String? ?? kPartStatusCompleted,
                  draft: data['draft']?.toString(),
                );
              } catch (_) {}
            }
            for (final entry in geminiThoughtSigs.entries) {
              final existingSig = chatService.getGeminiThoughtSignature(
                entry.key,
              );
              if (existingSig == null || existingSig.isEmpty) {
                await chatService.setGeminiThoughtSignature(
                  entry.key,
                  entry.value,
                );
              }
            }
            for (final entry in workspaceBindings.entries) {
              if (chatService.getConversationWorkspaceConfig(entry.key) ==
                  null) {
                await chatService.setConversationWorkspaceConfig(
                  entry.key,
                  entry.value,
                );
              }
            }
            for (final entry in fileRecords.entries) {
              if (chatService.getMessageFileRecords(entry.key).isEmpty) {
                for (final record in entry.value) {
                  await chatService.addMessageFileRecord(entry.key, record);
                }
              }
            }
            for (final entry in videoGenerations.entries) {
              if (!backupMessageIds.contains(entry.key)) continue;
              try {
                final existing = await chatService.videoPartsForMessages(
                  <String>[entry.key],
                );
                if (existing.isNotEmpty) continue;
                final data = entry.value;
                await chatService.upsertVideoGenerationPart(
                  assistantMessageId: entry.key,
                  argumentsJson: data['argumentsJson']?.toString() ?? '{}',
                  metadataJson: data['metadataJson']?.toString() ?? '{}',
                  status: data['status']?.toString() ?? kPartStatusInterrupted,
                  content: data['content']?.toString(),
                  createdAtMs: videoEntryInt(data['createdAtMs']),
                  updatedAtMs: videoEntryInt(data['updatedAtMs']),
                );
              } catch (_) {}
            }
            // Merge mode never creates a second active checkpoint for a
            // conversation that already has one; a checkpoint-less conversation
            // receives the backup's rows verbatim.
            final checkpointConversations = <String>{
              for (final checkpoint in contextCheckpoints)
                checkpoint.conversationId,
            };
            for (final conversationId in checkpointConversations) {
              if (chatService
                  .getContextCheckpoints(conversationId)
                  .isNotEmpty) {
                continue;
              }
              for (final checkpoint in contextCheckpoints.where(
                (c) => c.conversationId == conversationId,
              )) {
                await chatService.upsertContextCheckpoint(checkpoint);
              }
            }
          }
        } catch (error) {
          throw Exception('Chat history restore failed: $error');
        }
      }

      // Restore files
      if (cfg.includeFiles) {
        if (mode == RestoreMode.overwrite) {
          // Overwrite mode: Delete existing directories and copy all
          // Restore upload directory
          final uploadSrc = Directory(p.join(extractDir.path, 'upload'));
          if (await uploadSrc.exists()) {
            final uploadFiles = uploadSrc
                .listSync(recursive: true)
                .whereType<File>()
                .toList();
            // An archive with only an empty upload/ entry must not wipe local
            // files while restoring nothing.
            if (uploadFiles.isNotEmpty) {
              filesRestored = true;
              final dst = await _getUploadDir();
              if (await dst.exists()) {
                try {
                  await dst.delete(recursive: true);
                } catch (_) {}
              }
              await dst.create(recursive: true);
              for (final ent in uploadFiles) {
                final rel = p.relative(ent.path, from: uploadSrc.path);
                final target = File(p.join(dst.path, rel));
                await target.parent.create(recursive: true);
                await ent.copy(target.path);
              }
            }
          }

          // Restore images directory
          final imagesSrc = Directory(p.join(extractDir.path, 'images'));
          if (await imagesSrc.exists()) {
            final imageFiles = imagesSrc
                .listSync(recursive: true)
                .whereType<File>()
                .toList();
            if (imageFiles.isNotEmpty) {
              filesRestored = true;
              final dst = await _getImagesDir();
              if (await dst.exists()) {
                try {
                  await dst.delete(recursive: true);
                } catch (_) {}
              }
              await dst.create(recursive: true);
              for (final ent in imageFiles) {
                final rel = p.relative(ent.path, from: imagesSrc.path);
                final target = File(p.join(dst.path, rel));
                await target.parent.create(recursive: true);
                await ent.copy(target.path);
              }
            }
          }

          // Restore avatars directory
          final avatarsSrc = Directory(p.join(extractDir.path, 'avatars'));
          if (await avatarsSrc.exists()) {
            final avatarFiles = avatarsSrc
                .listSync(recursive: true)
                .whereType<File>()
                .toList();
            if (avatarFiles.isNotEmpty) {
              filesRestored = true;
              final dst = await _getAvatarsDir();
              if (await dst.exists()) {
                try {
                  await dst.delete(recursive: true);
                } catch (_) {}
              }
              await dst.create(recursive: true);
              for (final ent in avatarFiles) {
                final rel = p.relative(ent.path, from: avatarsSrc.path);
                final target = File(p.join(dst.path, rel));
                await target.parent.create(recursive: true);
                await ent.copy(target.path);
              }
            }
          }
        } else {
          // Merge mode: Only copy non-existing files
          // Merge upload directory
          final uploadSrc = Directory(p.join(extractDir.path, 'upload'));
          if (await uploadSrc.exists()) {
            final dst = await _getUploadDir();
            if (!await dst.exists()) {
              await dst.create(recursive: true);
            }
            for (final ent in uploadSrc.listSync(recursive: true)) {
              if (ent is File) {
                final rel = p.relative(ent.path, from: uploadSrc.path);
                final target = File(p.join(dst.path, rel));
                if (!await target.exists()) {
                  filesRestored = true;
                  await target.parent.create(recursive: true);
                  await ent.copy(target.path);
                }
              }
            }
          }

          // Merge images directory
          final imagesSrc = Directory(p.join(extractDir.path, 'images'));
          if (await imagesSrc.exists()) {
            final dst = await _getImagesDir();
            if (!await dst.exists()) {
              await dst.create(recursive: true);
            }
            for (final ent in imagesSrc.listSync(recursive: true)) {
              if (ent is File) {
                final rel = p.relative(ent.path, from: imagesSrc.path);
                final target = File(p.join(dst.path, rel));
                if (!await target.exists()) {
                  filesRestored = true;
                  await target.parent.create(recursive: true);
                  await ent.copy(target.path);
                }
              }
            }
          }

          // Merge avatars directory
          final avatarsSrc = Directory(p.join(extractDir.path, 'avatars'));
          if (await avatarsSrc.exists()) {
            final dst = await _getAvatarsDir();
            if (!await dst.exists()) {
              await dst.create(recursive: true);
            }
            for (final ent in avatarsSrc.listSync(recursive: true)) {
              if (ent is File) {
                final rel = p.relative(ent.path, from: avatarsSrc.path);
                final target = File(p.join(dst.path, rel));
                if (!await target.exists()) {
                  filesRestored = true;
                  await target.parent.create(recursive: true);
                  await ent.copy(target.path);
                }
              }
            }
          }
        }
      }

      if (mode == RestoreMode.overwrite) {
        try {
          final refs = await chatService.referencedVideoPaths();
          await GeneratedVideoStore().sweepOrphans(refs);
        } catch (_) {}
      }

      // A restored backup may still carry the retired fetch MCP entry; migrate
      // it into web_fetch_enabled_v1 exactly like a fresh app start.
      try {
        await McpProvider.applyLegacyFetchMigration();
      } catch (_) {}
      // A backup may also carry the pre-rename image server entry; keep its
      // toggle state when renaming it to `Illustrate` / `illustrate`.
      try {
        await McpProvider.migrateBuiltinImageSearchToolName();
      } catch (_) {}

      return ChatRestoreResult(
        restoredConversations: restoredConversations,
        restoredMessages: restoredMessages,
        filesRestored: filesRestored,
        settingsApplied: true,
      );
    } finally {
      try {
        await extractDir.delete(recursive: true);
      } catch (_) {}
    }
  }
}
