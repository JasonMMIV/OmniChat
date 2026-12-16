import 'dart:convert';
import 'dart:typed_data';

import 'package:OmniChat/core/services/api/api_request_encoding.dart';
import 'package:OmniChat/l10n/app_localizations_en.dart';
import 'package:OmniChat/l10n/app_localizations_zh.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiRequestEncoding.encodeJsonBody', () {
    test('returns UTF-8 bytes that decode back to the same object', () {
      final bytes = ApiRequestEncoding.encodeJsonBody(<String, dynamic>{
        'text': '中文🙂',
        'nested': <String, dynamic>{
          'list': <int>[1, 2, 3],
        },
      });

      expect(bytes, isA<Uint8List>());
      expect(jsonDecode(utf8.decode(bytes)), <String, dynamic>{
        'text': '中文🙂',
        'nested': <String, dynamic>{
          'list': <int>[1, 2, 3],
        },
      });
    });

    test('multi-byte UTF-8 boundary: exact limit passes, +1 byte throws', () {
      for (final value in <String>['ascii', '中文', '🙂']) {
        final body = <String, dynamic>{'v': value};
        final bytes = ApiRequestEncoding.encodeJsonBody(body);

        expect(
          () => ApiRequestEncoding.encodeJsonBody(
            body,
            maxBodyBytes: bytes.length,
          ),
          returnsNormally,
          reason: 'exact UTF-8 length for "$value" must pass',
        );
        expect(
          () => ApiRequestEncoding.encodeJsonBody(
            body,
            maxBodyBytes: bytes.length - 1,
          ),
          throwsA(isA<ApiRequestTooLargeException>()),
          reason: 'one byte over the limit for "$value" must throw',
        );
      }
    });

    test('exception carries only byte counts (no body / base64 / paths)', () {
      final sentinel = 'SENTINEL_${'A' * 100}';
      final body = <String, dynamic>{'prompt': sentinel};
      final bytes = ApiRequestEncoding.encodeJsonBody(body);

      try {
        ApiRequestEncoding.encodeJsonBody(body, maxBodyBytes: bytes.length - 1);
        fail('expected ApiRequestTooLargeException');
      } on ApiRequestTooLargeException catch (e) {
        expect(e.actualBytes, bytes.length);
        expect(e.limitBytes, bytes.length - 1);
        expect(e.toString(), isNot(contains('SENTINEL')));
        expect(e.toString(), isNot(contains('prompt')));
        expect(e.toString(), contains('${bytes.length}'));
      }
    });

    test('default ceiling is 32 MiB', () {
      expect(ApiRequestEncoding.defaultMaxJsonBodyBytes, 32 * 1024 * 1024);
    });

    test('the user-facing too-large message exists in every locale', () {
      expect(AppLocalizationsEn().apiRequestTooLarge, isNotEmpty);
      expect(AppLocalizationsZh().apiRequestTooLarge, isNotEmpty);
      expect(AppLocalizationsZhHans().apiRequestTooLarge, isNotEmpty);
      expect(AppLocalizationsZhHant().apiRequestTooLarge, isNotEmpty);
    });
  });
}
