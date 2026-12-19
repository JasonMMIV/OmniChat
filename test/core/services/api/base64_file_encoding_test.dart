// Streaming base64 encoding parity for `_encodeBase64File` (plan PR-5).

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/api/chat_api_service.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat_b64_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'streaming encode matches base64Encode across chunk boundaries',
    () async {
      // 100003 bytes is intentionally not a multiple of 3 or 4096 so chunked
      // conversion exercises padding and chunk-boundary buffering.
      final bytes = List<int>.generate(100003, (i) => (i * 31 + 7) & 0xFF);
      final file = File('${tempDir.path}/clip.mp4');
      await file.writeAsBytes(bytes);

      final encoded = await ChatApiService.debugEncodeBase64File(file.path);
      expect(encoded, base64Encode(bytes));
    },
  );

  test('withPrefix keeps the data URI MIME prefix', () async {
    const bytes = <int>[1, 2, 3, 4, 5, 250, 251, 252];
    final file = File('${tempDir.path}/sound.mp3');
    await file.writeAsBytes(bytes);

    final encoded = await ChatApiService.debugEncodeBase64File(
      file.path,
      withPrefix: true,
    );
    expect(encoded, 'data:audio/mpeg;base64,${base64Encode(bytes)}');
  });

  test('empty files encode to an empty payload', () async {
    final file = File('${tempDir.path}/empty.m4a');
    await file.writeAsBytes(const <int>[]);

    expect(await ChatApiService.debugEncodeBase64File(file.path), '');
    expect(
      await ChatApiService.debugEncodeBase64File(file.path, withPrefix: true),
      'data:audio/mp4;base64,',
    );
  });

  test('missing files still throw FileSystemException', () async {
    final missing = '${tempDir.path}/missing.mp4';
    await expectLater(
      ChatApiService.debugEncodeBase64File(missing),
      throwsA(isA<FileSystemException>()),
    );
  });
}
