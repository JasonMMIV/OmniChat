import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/features/sketch/services/sketch_storage.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('sketch_storage_test_');
    SketchStorage.debugUploadDirectoryOverride = tempDir.path;
    SketchStorage.debugTimestampMicrosOverride = 1234567890;
  });

  tearDown(() async {
    SketchStorage.debugUploadDirectoryOverride = null;
    SketchStorage.debugTimestampMicrosOverride = null;
    try {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  test('writes sketch_<ts>.<ext> atomically without leaving .tmp', () async {
    final bytes = Uint8List.fromList([1, 2, 3, 4]);
    final path = await SketchStorage.save(bytes, ext: 'png');
    expect(
      path,
      '${tempDir.path}${Platform.pathSeparator}sketch_1234567890.png',
    );
    final file = File(path);
    expect(await file.exists(), isTrue);
    expect(await file.readAsBytes(), bytes);
    final leftovers = tempDir
        .listSync()
        .where((e) => e.path.endsWith('.tmp'))
        .toList();
    expect(leftovers, isEmpty);
  });

  test('normalizes leading dot in extension', () async {
    final path = await SketchStorage.save(Uint8List.fromList([1]), ext: '.jpg');
    expect(path.endsWith('sketch_1234567890.jpg'), isTrue);
  });

  test('retries next suffix when the stem tmp is already taken', () async {
    final blocker = File(
      '${tempDir.path}${Platform.pathSeparator}sketch_1234567890.tmp',
    );
    await blocker.writeAsBytes([9]);
    final path = await SketchStorage.save(
      Uint8List.fromList([1, 2]),
      ext: 'png',
    );
    expect(path.endsWith('sketch_1234567890_1.png'), isTrue);
    expect(await File(path).readAsBytes(), [1, 2]);
    expect(await blocker.exists(), isTrue);
  });

  test(
    'retries next suffix when target already exists and cleans tmp',
    () async {
      final existing = File(
        '${tempDir.path}${Platform.pathSeparator}sketch_1234567890.png',
      );
      await existing.writeAsBytes([7]);
      final path = await SketchStorage.save(
        Uint8List.fromList([1, 2, 3]),
        ext: 'png',
      );
      expect(path.endsWith('sketch_1234567890_1.png'), isTrue);
      expect(await existing.readAsBytes(), [7]);
      final leftovers = tempDir
          .listSync()
          .where((e) => e.path.endsWith('.tmp'))
          .toList();
      expect(leftovers, isEmpty);
    },
  );

  test('directory failure maps to sketchSaveFailed', () async {
    final blocker = File('${tempDir.path}${Platform.pathSeparator}blocker');
    await blocker.writeAsBytes([1]);
    SketchStorage.debugUploadDirectoryOverride =
        '${blocker.path}${Platform.pathSeparator}sub';
    await expectLater(
      SketchStorage.save(Uint8List.fromList([1]), ext: 'png'),
      throwsA(
        isA<SketchStorageException>().having(
          (e) => e.code,
          'code',
          'sketchSaveFailed',
        ),
      ),
    );
  });
}
