// Plan §C: the OCR cache is keyed by file CONTENT + provider + model + prompt
// digest + flow version (never the path). Failed / empty / early-return results
// are not cached, same-key concurrent calls run OCR once, and the in-flight
// entry is always cleared.
import 'dart:async';
import 'dart:io';

import 'package:OmniChat/features/home/services/ocr_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('omnichat_ocr_cache_');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  Future<File> writeFile(String name, String content) async {
    final file = File('${dir.path}/$name');
    await file.writeAsString(content);
    return file;
  }

  group('OcrService.resolveOcrText cache key', () {
    test('same content hits across file names and mtime changes', () async {
      var calls = 0;
      final service = OcrService();
      Future<String?> run(List<String> paths) async {
        calls++;
        return 'TEXT';
      }

      final a = await writeFile('a.png', 'same-content');
      final b = await writeFile('b.png', 'same-content');

      expect(
        await service.resolveOcrText(
          [a.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: run,
        ),
        'TEXT',
      );
      expect(calls, 1);

      // Different path, same bytes → cache hit (no second OCR).
      expect(
        await service.resolveOcrText(
          [b.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: run,
        ),
        'TEXT',
      );
      expect(calls, 1);

      // mtime changed but content is identical → still a hit.
      await a.setLastModified(DateTime(2035, 1, 1));
      expect(
        await service.resolveOcrText(
          [a.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: run,
        ),
        'TEXT',
      );
      expect(calls, 1);
    });

    test(
      'content, provider, model, prompt and version changes all miss',
      () async {
        var calls = 0;
        final service = OcrService();
        Future<String?> run(List<String> paths) async {
          calls++;
          return 'TEXT_$calls';
        }

        final file = await writeFile('a.png', 'v1');
        Future<String?> resolve({
          String provider = 'p',
          String model = 'm',
          String prompt = 'prompt',
          int version = OcrService.ocrCacheVersion,
        }) => service.resolveOcrText(
          [file.path],
          providerId: provider,
          modelId: model,
          prompt: prompt,
          run: run,
          version: version,
        );

        await resolve();
        expect(calls, 1);

        await resolve(provider: 'p2');
        await resolve(model: 'm2');
        await resolve(prompt: 'prompt2');
        await resolve(version: OcrService.ocrCacheVersion + 1);
        expect(calls, 5);

        // Overwriting the same path changes the content hash → miss.
        await file.writeAsString('v2');
        await resolve();
        expect(calls, 6);
      },
    );

    test('failed, empty and early-return results are not cached', () async {
      final file = await writeFile('a.png', 'content');
      final service = OcrService();

      var failures = 0;
      Future<String?> failing(List<String> paths) async {
        failures++;
        throw StateError('ocr failure');
      }

      expect(
        await service.resolveOcrText(
          [file.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: failing,
        ),
        isNull,
      );
      // In-flight entry must be cleared even when the runner throws.
      expect(
        await service.resolveOcrText(
          [file.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: failing,
        ),
        isNull,
      );
      expect(failures, 2);

      var empties = 0;
      Future<String?> empty(List<String> paths) async {
        empties++;
        return '   ';
      }

      expect(
        await service.resolveOcrText(
          [file.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: empty,
        ),
        isNull,
      );
      expect(
        await service.resolveOcrText(
          [file.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: empty,
        ),
        isNull,
      );
      expect(empties, 2);

      var earlyReturns = 0;
      Future<String?> early(List<String> paths) async {
        earlyReturns++;
        return '';
      }

      expect(
        await service.resolveOcrText(
          [file.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: early,
        ),
        isNull,
      );
      expect(
        await service.resolveOcrText(
          [file.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: early,
        ),
        isNull,
      );
      expect(earlyReturns, 2);
    });

    test('concurrent identical content runs OCR once', () async {
      final a = await writeFile('a.png', 'same');
      final b = await writeFile('b.png', 'same');
      final service = OcrService();
      final gate = Completer<void>();
      var calls = 0;

      Future<String?> run(List<String> paths) async {
        calls++;
        await gate.future;
        return 'TEXT';
      }

      final first = service.resolveOcrText(
        [a.path],
        providerId: 'p',
        modelId: 'm',
        prompt: 'prompt',
        run: run,
      );
      final second = service.resolveOcrText(
        [b.path],
        providerId: 'p',
        modelId: 'm',
        prompt: 'prompt',
        run: run,
      );

      // Let both calls compute their content keys and register in-flight.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      gate.complete();

      expect(await Future.wait([first, second]), <String?>['TEXT', 'TEXT']);
      expect(calls, 1);
    });

    test(
      'duplicate images in one round run OCR once and output two copies',
      () async {
        final a = await writeFile('a.png', 'same');
        final b = await writeFile('b.png', 'same');
        final service = OcrService();
        var calls = 0;

        final text = await service.resolveOcrText(
          [a.path, b.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: (paths) async {
            calls++;
            return 'TEXT';
          },
        );

        expect(calls, 1);
        expect(text, 'TEXT\nTEXT');
      },
    );

    test('unreadable paths bypass the cache but still run OCR', () async {
      var calls = 0;
      final service = OcrService();
      final missing = '${dir.path}/missing.png';

      expect(
        await service.resolveOcrText(
          [missing],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: (paths) async {
            calls++;
            return 'TEXT';
          },
        ),
        'TEXT',
      );
      expect(
        await service.resolveOcrText(
          [missing],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: (paths) async {
            calls++;
            return 'TEXT';
          },
        ),
        'TEXT',
      );
      expect(calls, 2);
      expect(service.cacheSize, 0);
    });

    test('LRU keeps only maxCacheEntries', () async {
      final service = OcrService(maxCacheEntries: 2);
      final a = await writeFile('a.png', 'a');
      final b = await writeFile('b.png', 'b');
      final c = await writeFile('c.png', 'c');

      Future<String?> run(List<String> paths) async => 'TEXT';

      for (final file in [a, b, c]) {
        await service.resolveOcrText(
          [file.path],
          providerId: 'p',
          modelId: 'm',
          prompt: 'prompt',
          run: run,
        );
      }
      expect(service.cacheSize, 2);
    });
  });
}
