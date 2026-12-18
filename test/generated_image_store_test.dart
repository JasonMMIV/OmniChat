import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:OmniChat/core/services/file/generated_image_store.dart';

Uint8List _png({int width = 4, int height = 4}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(10, 120, 200));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('omnichat-gen-img-');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('writes a gen_ file and reports size and hash', () async {
    final saved = await GeneratedImageStore.save(
      _png(width: 7, height: 5),
      mime: 'image/png',
      usedEdits: false,
      directory: dir.path,
    );
    expect(saved.path, endsWith('.png'));
    expect(saved.path, contains('gen_'));
    expect(saved.width, 7);
    expect(saved.height, 5);
    expect(saved.sha256.length, 64);
    expect(File(saved.path).existsSync(), isTrue);
  });

  test('uses the edit_ prefix for image-to-image results', () async {
    final saved = await GeneratedImageStore.save(
      _png(),
      mime: 'image/png',
      usedEdits: true,
      directory: dir.path,
    );
    expect(saved.path, contains('edit_'));
  });

  test('rejects non-image bytes', () async {
    expect(
      () => GeneratedImageStore.save(
        Uint8List.fromList([1, 2, 3, 4]),
        mime: 'image/png',
        usedEdits: false,
        directory: dir.path,
      ),
      throwsA(
        isA<GeneratedImageStoreException>().having(
          (e) => e.code,
          'code',
          'image_decode_failed',
        ),
      ),
    );
  });

  test('rejects an empty payload', () async {
    expect(
      () => GeneratedImageStore.save(
        Uint8List(0),
        mime: 'image/png',
        usedEdits: false,
        directory: dir.path,
      ),
      throwsA(isA<GeneratedImageStoreException>()),
    );
  });

  test('rejects BMP bytes even when declared as image/png', () async {
    final bmp = img.encodeBmp(img.Image(width: 2, height: 2));
    await expectLater(
      GeneratedImageStore.save(
        Uint8List.fromList(bmp),
        mime: 'image/png',
        usedEdits: false,
        directory: dir.path,
      ),
      throwsA(
        isA<GeneratedImageStoreException>().having(
          (e) => e.code,
          'code',
          'image_decode_failed',
        ),
      ),
    );
  });

  test('header size read works without decoding pixels', () {
    final bytes = _png(width: 11, height: 7);
    expect(GeneratedImageStore.outputDimensionsOf(bytes), (11, 7));
    expect(GeneratedImageStore.dimensionsOf(bytes), (11, 7));
    expect(GeneratedImageStore.outputDimensionsOf(Uint8List(0)), isNull);
  });

  test('output caps allow 8K square but not beyond it', () {
    // 8192×8192 = 67.1 MP (Nano Banana 3 8K), under the 72 MP output cap.
    expect(
      GeneratedImageStore.withinOutputLimits(40 * 1024 * 1024, 8192, 8192),
      isTrue,
    );
    // The source caps stay at 40 MP.
    expect(
      GeneratedImageStore.withinLimits(40 * 1024 * 1024, 8192, 8192),
      isFalse,
    );
    expect(GeneratedImageStore.withinOutputLimits(1024, 9000, 100), isFalse);
    expect(
      GeneratedImageStore.withinOutputLimits(
        GeneratedImageStore.maxOutputBytes + 1,
        100,
        100,
      ),
      isFalse,
    );
  });

  test('leaves no temporary file behind on success', () async {
    await GeneratedImageStore.save(
      _png(),
      mime: 'image/png',
      usedEdits: false,
      directory: dir.path,
    );
    final leftovers = dir
        .listSync()
        .where((e) => e.path.contains('.tmp'))
        .toList();
    expect(leftovers, isEmpty);
  });
}
