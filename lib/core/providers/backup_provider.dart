import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/backup.dart';
import '../services/chat/chat_service.dart';
import '../services/backup/backup_encryption.dart';
import '../services/backup/data_sync.dart';
import '../services/logging/flutter_logger.dart';
import '../services/chat/storage/chat_backup_restorer.dart';

/// Result of a WebDAV or Dropbox backup upload.
class BackupUploadResult {
  const BackupUploadResult({
    required this.success,
    required this.encrypted,
    this.remotePath,
    this.error,
  });

  final bool success;

  /// True when a non-empty password was supplied, so the archive carries an
  /// encrypted `settings.enc.json` entry.
  final bool encrypted;

  /// Remote path reported by Dropbox uploads.
  final String? remotePath;

  /// Technical failure detail; localized messaging is built by the UI.
  final String? error;
}

class BackupProvider extends ChangeNotifier {
  final DataSync _dataSync;
  WebDavConfig _cfg;
  DropboxConfig _dropboxCfg;
  bool _busy = false;
  String? _message;

  /// Called after a successful restore. The memory provider uses this to drop
  /// its process-local cache so restored entries appear without a restart.
  final Future<void> Function()? onRestored;

  BackupProvider({
    required ChatService chatService,
    WebDavConfig? initialConfig,
    DropboxConfig? initialDropboxConfig,
    this.onRestored,
  }) : _dataSync = DataSync(chatService: chatService),
       _cfg = initialConfig ?? const WebDavConfig(),
       _dropboxCfg = initialDropboxConfig ?? const DropboxConfig();

  WebDavConfig get config => _cfg;
  DropboxConfig get dropboxConfig => _dropboxCfg;
  bool get busy => _busy;
  String? get message => _message;

  void updateConfig(WebDavConfig cfg) {
    _cfg = cfg;
    notifyListeners();
  }

  void updateDropboxConfig(DropboxConfig cfg) {
    _dropboxCfg = cfg;
    notifyListeners();
  }

  Future<void> test() async {
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      await _dataSync.testWebdav(_cfg);
      _message = 'OK';
    } catch (e) {
      _message = e.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> testDropbox(DropboxConfig cfg) async {
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      await _dataSync.testDropbox(cfg);
      _message = 'OK';
    } catch (e) {
      _message = e.toString();
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<BackupUploadResult> backup({String? password}) async {
    _busy = true;
    _message = null;
    notifyListeners();
    final encrypted = password != null && password.isNotEmpty;
    try {
      await _dataSync.backupToWebDav(_cfg, password: password);
      return BackupUploadResult(success: true, encrypted: encrypted);
    } catch (e) {
      _message = e.toString();
      return BackupUploadResult(
        success: false,
        encrypted: encrypted,
        error: e.toString(),
      );
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<BackupUploadResult> backupDropbox(
    DropboxConfig cfg, {
    String? password,
  }) async {
    _busy = true;
    _message = null;
    notifyListeners();
    final encrypted = password != null && password.isNotEmpty;
    try {
      final uploadedPath = await _dataSync.backupToDropbox(
        cfg,
        password: password,
      );
      return BackupUploadResult(
        success: true,
        encrypted: encrypted,
        remotePath: uploadedPath,
      );
    } catch (e) {
      _message = e.toString();
      return BackupUploadResult(
        success: false,
        encrypted: encrypted,
        error: e.toString(),
      );
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> _notifyRestored() async {
    final callback = onRestored;
    if (callback == null) return;
    try {
      await callback();
    } catch (e, st) {
      FlutterLogger.log(
        'Backup restore callback failed: $e\n$st',
        tag: 'backup',
      );
    }
  }

  /// Downloads a WebDAV backup into a temp file without restoring it.
  ///
  /// Returns null and stores the failure in [message] when the download fails.
  /// The caller owns the returned file and must delete it.
  Future<File?> downloadFromItem(BackupFileItem item) async {
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      return await _dataSync.downloadWebDavBackupToTemp(_cfg, item);
    } catch (e) {
      _message = e.toString();
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Downloads a Dropbox backup into a temp file without restoring it.
  ///
  /// Returns null and stores the failure in [message] when the download fails.
  /// The caller owns the returned file and must delete it.
  Future<File?> downloadDropboxFromItem(
    DropboxConfig cfg,
    BackupFileItem item,
  ) async {
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      return await _dataSync.downloadDropboxBackupToTemp(cfg, item);
    } catch (e) {
      _message = e.toString();
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// Restores a previously downloaded backup file without downloading again.
  ///
  /// [cfg] must carry the includeChats/includeFiles flags of the source: for
  /// Dropbox restores pass a `WebDavConfig` built from the Dropbox config, so
  /// the WebDAV config of this provider is not applied by mistake.
  Future<ChatRestoreResult?> restoreFromDownloadedFile(
    File file,
    WebDavConfig cfg, {
    RestoreMode mode = RestoreMode.overwrite,
    String? backupPassword,
  }) async {
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      final result = await _dataSync.restoreFromLocalFile(
        file,
        cfg,
        mode: mode,
        backupPassword: backupPassword,
      );
      await _notifyRestored();
      return result;
    } on BackupPasswordRequiredException {
      rethrow;
    } on BackupWrongPasswordException {
      rethrow;
    } on BackupEncryptionFormatException {
      rethrow;
    } catch (e) {
      _message = e.toString();
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<List<BackupFileItem>> listRemote() async {
    return _dataSync.listBackupFiles(_cfg);
  }

  Future<List<BackupFileItem>> listDropboxRemote(DropboxConfig cfg) async {
    return _dataSync.listDropboxBackupFiles(cfg);
  }

  Future<List<BackupFileItem>> deleteAndReload(BackupFileItem item) async {
    await _dataSync.deleteWebDavBackupFile(_cfg, item);
    return _dataSync.listBackupFiles(_cfg);
  }

  Future<List<BackupFileItem>> deleteAndReloadDropbox(
    DropboxConfig cfg,
    BackupFileItem item,
  ) async {
    await _dataSync.deleteDropboxBackupFile(cfg, item);
    return _dataSync.listDropboxBackupFiles(cfg);
  }

  Future<File> exportToFile({String? password}) =>
      _dataSync.exportToFile(_cfg, password: password);

  Future<ChatRestoreResult?> restoreFromLocalFile(
    File file, {
    RestoreMode mode = RestoreMode.overwrite,
    String? backupPassword,
  }) async {
    _busy = true;
    _message = null;
    notifyListeners();
    try {
      final result = await _dataSync.restoreFromLocalFile(
        file,
        _cfg,
        mode: mode,
        backupPassword: backupPassword,
      );
      await _notifyRestored();
      return result;
    } on BackupPasswordRequiredException {
      rethrow;
    } on BackupWrongPasswordException {
      rethrow;
    } on BackupEncryptionFormatException {
      rethrow;
    } catch (e) {
      _message = e.toString();
      return null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }
}
