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
