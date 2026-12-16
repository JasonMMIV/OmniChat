import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../../utils/app_directories.dart';

class SketchStorageException implements Exception {
  const SketchStorageException(this.code, [this.detail = '']);

  /// sketchSaveFailed
  final String code;
  final String detail;

  @override
  String toString() => detail.isEmpty
      ? 'SketchStorageException($code)'
      : 'SketchStorageException($code): $detail';
}

class SketchStorage {
  SketchStorage._();

  static const String filePrefix = 'sketch_';

  /// Test seam: redirects saves to a temporary directory.
  @visibleForTesting
  static String? debugUploadDirectoryOverride;

  /// Test seam: pins the timestamp used in the filename.
  @visibleForTesting
  static int? debugTimestampMicrosOverride;

  /// Writes [bytes] to `upload/sketch_<micros>.<ext>` atomically:
  /// reserve `<stem>.tmp` with an exclusive create, write + flush, then rename.
  static Future<String> save(Uint8List bytes, {required String ext}) async {
    final cleanExt = ext.toLowerCase().replaceFirst('.', '');
    final Directory dir;
    try {
      dir = debugUploadDirectoryOverride != null
          ? Directory(debugUploadDirectoryOverride!)
          : await AppDirectories.getUploadDirectory();
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
    } catch (e) {
      throw SketchStorageException('sketchSaveFailed', e.toString());
    }

    final baseMicros =
        debugTimestampMicrosOverride ?? DateTime.now().microsecondsSinceEpoch;
    for (var attempt = 0; attempt < 100; attempt++) {
      final stem = attempt == 0
          ? '$filePrefix$baseMicros'
          : '$filePrefix${baseMicros}_$attempt';
      final tmp = File(p.join(dir.path, '$stem.tmp'));
      try {
        await tmp.create(exclusive: true);
      } on FileSystemException {
        continue; // stem already reserved / exists
      }
      try {
        await tmp.writeAsBytes(bytes, flush: true);
      } catch (e) {
        await _tryDelete(tmp);
        throw SketchStorageException('sketchSaveFailed', e.toString());
      }
      final target = File(p.join(dir.path, '$stem.$cleanExt'));
      try {
        if (await target.exists()) {
          await _tryDelete(tmp);
          continue;
        }
      } catch (_) {
        await _tryDelete(tmp);
        throw const SketchStorageException(
          'sketchSaveFailed',
          'Target check failed',
        );
      }
      try {
        await tmp.rename(target.path);
        return target.path;
      } on FileSystemException catch (e) {
        await _tryDelete(tmp);
        bool targetExists = false;
        try {
          targetExists = await target.exists();
        } catch (_) {}
        if (targetExists) continue; // lost the rename race; try next suffix
        throw SketchStorageException('sketchSaveFailed', e.message);
      }
    }
    throw const SketchStorageException(
      'sketchSaveFailed',
      'No available file name',
    );
  }

  static Future<void> _tryDelete(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
