// Shared 24 MiB inline media budget contract (32 MiB JSON body cap minus 8 MiB
// headroom). Pure Dart tests over temp files.

import 'dart:io';

import 'package:OmniChat/core/services/api/api_request_encoding.dart';
import 'package:OmniChat/core/services/api/inline_media_budget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('budget is 24 MiB = 32 MiB body cap - 8 MiB headroom', () {
    expect(inlineMediaBudgetBytes, 24 * 1024 * 1024);
    expect(inlineAudioBudgetBytes, inlineMediaBudgetBytes);
    expect(
      ApiRequestEncoding.defaultMaxJsonBodyBytes - inlineMediaBudgetBytes,
      8 * 1024 * 1024,
    );
  });

  test('InlineMediaBudgetExceededException only carries byte counts', () {
    const e = InlineMediaBudgetExceededException(
      requiredBytes: 25165825,
      budgetBytes: 25165824,
    );
    expect(e.code, 'inline_media_too_large');
    expect(e.toString(), contains('25165825'));
    expect(e.toString(), contains('25165824'));
  });

  test('dataUriBase64PayloadLength counts only base64 payloads', () {
    expect(dataUriBase64PayloadLength('data:audio/wav;base64,AAAA'), 4);
    expect(dataUriBase64PayloadLength('data:audio/wav,raw'), 0);
    expect(dataUriBase64PayloadLength('not-a-uri'), 0);
  });

  test(
    'mediaEncodedBytesForPath handles stat, data URI and remote URL',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'omnichat_media_budget_',
      );
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final file = File('${dir.path}/clip.mp4');
      await file.writeAsBytes(List<int>.filled(300, 1));
      expect(await mediaEncodedBytesForPath(file.path), 400);
      expect(
        await mediaEncodedBytesForPath('data:video/mp4;base64,${'A' * 12}'),
        12,
      );
      expect(await mediaEncodedBytesForPath('https://example.com/a.mp4'), 0);

      final missing = File('${dir.path}/missing.mp4');
      await expectLater(
        mediaEncodedBytesForPath(missing.path),
        throwsA(isA<FileSystemException>()),
      );
      final empty = File('${dir.path}/empty.mp4');
      await empty.writeAsBytes(const <int>[]);
      await expectLater(
        mediaEncodedBytesForPath(empty.path),
        throwsA(isA<FileSystemException>()),
      );
    },
  );

  test('InlineMediaUnreadableException never exposes a path', () {
    const e = InlineMediaUnreadableException('clip.mp4');
    expect(e.code, 'video_unreadable');
    expect(e.toString(), isNot(contains('/')));
    expect(e.toString(), isNot(contains('\\')));
  });
}
