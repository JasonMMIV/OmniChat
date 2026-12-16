import 'dart:io';
import 'dart:typed_data';

import 'package:OmniChat/core/services/api/tool_image_codec.dart'
    show
        ToolImageCache,
        ToolImageCodec,
        ToolImageCodecException,
        ToolImageTarget,
        ToolImageTargetLimits;
import 'package:OmniChat/core/services/api/vision_image_codec.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  setUp(VisionImageCache.clear);
  tearDown(VisionImageCache.clear);

  group('VisionImageSpec', () {
    test('resolves the tool/user/ocr matrix', () {
      final claudeTool = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.tool,
      );
      expect(claudeTool.maxLongestEdge, 1568);
      expect(claudeTool.maxRawBytes, 12 * 1024 * 1024);
      expect(claudeTool.maxBase64Bytes, 5033164);
      expect(claudeTool.maxTotalBase64Bytes, 18 * 1024 * 1024);
      expect(claudeTool.maxImagesPerRequest, 8);
      expect(claudeTool.passThroughJpegWebpBytes, 1536 * 1024);
      expect(claudeTool.passThroughPngBytes, 150 * 1024);
      expect(claudeTool.jpegQualities, [90, 80, 70, 60]);
      expect(claudeTool.minDownscaleEdge, 768);

      final claudeUser = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
        modelId: 'claude-sonnet-4-5',
      );
      expect(claudeUser.maxLongestEdge, 1568);
      expect(claudeUser.maxRawBytes, 20 * 1024 * 1024);
      expect(claudeUser.jpegQualities, [90, 82, 72, 62]);

      final claudeHigh = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
        modelId: 'claude-opus-4-7',
      );
      expect(claudeHigh.maxLongestEdge, 2576);
      final claudeHighTool = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.tool,
        modelId: 'claude-opus-4-7',
      );
      expect(claudeHighTool.maxLongestEdge, 1568);

      final openAiUser = VisionImageSpec.resolve(
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.user,
      );
      expect(openAiUser.maxLongestEdge, 2048);
      expect(openAiUser.maxBase64Bytes, 3670016);
      expect(openAiUser.maxTotalBase64Bytes, 12 * 1024 * 1024);
      expect(openAiUser.maxImagesPerRequest, 8);
      expect(openAiUser.passThroughJpegWebpBytes, 1258291);
      expect(openAiUser.jpegQualities, [88, 78, 68, 58]);
      expect(openAiUser.allowedPassThroughMimes, isNot(contains('image/heic')));

      final geminiUser = VisionImageSpec.resolve(
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
      );
      expect(geminiUser.maxLongestEdge, 2048);
      expect(geminiUser.maxImagesPerRequest, 16);
      expect(
        geminiUser.allowedPassThroughMimes,
        containsAll(<String>['image/heic', 'image/heif']),
      );

      final claudeOcr = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.ocr,
        modelId: 'claude-sonnet-4-5',
      );
      expect(claudeOcr.maxLongestEdge, 1568);
      expect(claudeOcr.passThroughJpegWebpBytes, 3145728);
      expect(claudeOcr.passThroughPngBytes, 2621440);
      expect(claudeOcr.jpegQualities, [92, 85, 76]);
      expect(claudeOcr.minDownscaleEdge, 1024);

      final claudeOcrHigh = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.ocr,
        modelId: 'claude-sonnet-4-7',
      );
      expect(claudeOcrHigh.maxLongestEdge, 2576);

      final openAiOcr = VisionImageSpec.resolve(
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.ocr,
      );
      expect(openAiOcr.maxLongestEdge, 2576);
      expect(openAiOcr.maxBase64Bytes, 3670016);
      expect(openAiOcr.maxTotalBase64Bytes, 12 * 1024 * 1024);

      final geminiOcr = VisionImageSpec.resolve(
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.ocr,
      );
      expect(geminiOcr.maxLongestEdge, 2576);
      expect(geminiOcr.maxBase64Bytes, 5033164);
      expect(geminiOcr.maxTotalBase64Bytes, 18874368);
    });

    test('cache tags differ across specs', () {
      final a = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
        modelId: 'claude-sonnet-4-5',
      );
      final b = VisionImageSpec.resolve(
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
        modelId: 'claude-sonnet-4-7',
      );
      final c = VisionImageSpec.resolve(
        target: VisionImageTarget.gemini,
        profile: VisionImageProfile.user,
        modelId: 'claude-sonnet-4-5',
      );
      expect(a.cacheTag, isNot(b.cacheTag));
      expect(a.cacheTag, isNot(c.cacheTag));
    });

    test('isClaudeHighResVisionModel matches 4.7+/5.x only', () {
      expect(isClaudeHighResVisionModel('claude-sonnet-4-7'), isTrue);
      expect(isClaudeHighResVisionModel('claude-opus-4.7'), isTrue);
      expect(isClaudeHighResVisionModel('claude-4-8'), isTrue);
      expect(isClaudeHighResVisionModel('anthropic/claude-foo-5'), isTrue);
      expect(isClaudeHighResVisionModel('claude-5'), isTrue);
      expect(isClaudeHighResVisionModel('claude-sonnet-4-6'), isFalse);
      expect(isClaudeHighResVisionModel('claude-3-5-sonnet'), isFalse);
      expect(isClaudeHighResVisionModel('gpt-4o'), isFalse);
      expect(isClaudeHighResVisionModel(''), isFalse);
    });
  });

  group('VisionImageCodec pass-through', () {
    test('compact JPEG passes through and strips EXIF/XMP/IPTC/COM while '
        'keeping ICC', () async {
      final base = img.encodeJpg(_gradientImage(256, 192), quality: 75);
      final withMeta = _insertJpegSegmentsAfterSoi(base, [
        _jpegSegment(0xE1, _asciiBytes('Exif\x00\x00GPS_SECRET')),
        _jpegSegment(
          0xE1,
          _asciiBytes('http://ns.adobe.com/xap/1.0/\x00<XMP_SECRET/>'),
        ),
        _jpegSegment(0xED, _asciiBytes('Photoshop 3.0\x00IPTC_SECRET')),
        _jpegSegment(0xFE, _asciiBytes('PRIVATE_COMMENT')),
        _jpegSegment(0xE2, _asciiBytes('ICC_PROFILE\x00ICC_SECRET')),
        _jpegSegment(0xE2, _asciiBytes('MPF\x00MPF_SECRET')),
      ]);

      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: withMeta,
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
      );

      expect(encoded.wasPassThrough, isTrue);
      expect(encoded.mime, 'image/jpeg');
      expect(encoded.width, 256);
      expect(encoded.height, 192);
      expect(_containsAscii(encoded.bytes, 'GPS_SECRET'), isFalse);
      expect(_containsAscii(encoded.bytes, 'XMP_SECRET'), isFalse);
      expect(_containsAscii(encoded.bytes, 'IPTC_SECRET'), isFalse);
      expect(_containsAscii(encoded.bytes, 'PRIVATE_COMMENT'), isFalse);
      expect(_containsAscii(encoded.bytes, 'ICC_SECRET'), isTrue);
      expect(_containsAscii(encoded.bytes, 'MPF_SECRET'), isFalse);
    });

    test('compact PNG chunks are filtered losslessly', () async {
      final base = img.encodePng(_gradientImage(64, 48));
      final withMeta = _insertPngChunksAfterIhdr(base, [
        _pngChunk('tEXt', _asciiBytes('Comment\x00SECRET_TEXT')),
        _pngChunk('eXIf', _asciiBytes('EXIF_SECRET')),
        _pngChunk('tIME', <int>[0, 0, 0, 0, 0, 0, 0]),
      ]);

      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: withMeta,
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.user,
      );

      expect(encoded.wasPassThrough, isTrue);
      expect(encoded.mime, 'image/png');
      expect(encoded.width, 64);
      expect(encoded.height, 48);
      expect(_containsAscii(encoded.bytes, 'SECRET_TEXT'), isFalse);
      expect(_containsAscii(encoded.bytes, 'eXIf'), isFalse);
      expect(_containsAscii(encoded.bytes, 'tEXt'), isFalse);
      expect(_containsAscii(encoded.bytes, 'EXIF_SECRET'), isFalse);
    });

    test(
      'clean WebP passes through while EXIF-bearing WebP re-encodes',
      () async {
        final base = img.encodeWebP(_gradientImage(64, 48));
        final clean = await const VisionImageCodec().normalizeBytes(
          bytes: base,
          target: VisionImageTarget.claude,
          profile: VisionImageProfile.user,
        );
        expect(clean.wasPassThrough, isTrue);
        expect(clean.mime, 'image/webp');

        final withExif = _appendWebpChunk(
          base,
          'EXIF',
          _asciiBytes('EXIF_SECRET'),
        );
        final reencoded = await const VisionImageCodec().normalizeBytes(
          bytes: withExif,
          target: VisionImageTarget.claude,
          profile: VisionImageProfile.user,
        );
        expect(reencoded.wasPassThrough, isFalse);
        expect(reencoded.mime, isNot('image/webp'));
        expect(reencoded.mime, anyOf('image/jpeg', 'image/png'));
        expect(_containsAscii(reencoded.bytes, 'EXIF_SECRET'), isFalse);
      },
    );

    test('EXIF-rotated JPEG is never passed through and is baked', () async {
      final base = img.encodeJpg(_gradientImage(40, 20), quality: 90);
      final rotated = _insertJpegSegmentsAfterSoi(base, [
        _jpegSegment(0xE1, _exifOrientationPayload(6)),
      ]);

      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: rotated,
        target: VisionImageTarget.responses,
        profile: VisionImageProfile.user,
      );

      expect(encoded.wasPassThrough, isFalse);
      expect(encoded.mime, 'image/jpeg');
      expect(encoded.width, 20);
      expect(encoded.height, 40);
    });

    test('anti-bloat guard keeps a smaller stripped original', () async {
      final base = img.encodeJpg(_gradientImage(256, 192), quality: 40);
      final padded = _withJpegPadding(base, 1700 * 1024);
      expect(padded.length, greaterThan(1536 * 1024));

      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: padded,
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
      );

      expect(encoded.wasPassThrough, isTrue);
      expect(encoded.mime, 'image/jpeg');
      expect(encoded.bytes.length, lessThan(padded.length));
      expect(encoded.bytes.length, lessThan(200 * 1024));
    });

    test('compact small PNG passes through without recompression', () async {
      final base = img.encodePng(_gradientImage(24, 16));
      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: base,
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.tool,
      );
      expect(encoded.wasPassThrough, isTrue);
      expect(encoded.mime, 'image/png');
      expect(encoded.bytes.length, lessThanOrEqualTo(base.length));
    });
  });

  group('VisionImageCodec re-encode', () {
    test('opaque noisy RGBA PNG above 150 KB flattens to JPEG', () async {
      final image = _noiseRgbaImage(320, 240);
      image.setPixelRgba(0, 0, 10, 20, 30, 240);
      final bytes = img.encodePng(image);
      expect(bytes.length, greaterThan(150 * 1024));

      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: bytes,
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.user,
      );

      expect(encoded.mime, 'image/jpeg');
      expect(encoded.wasPassThrough, isFalse);
    });

    test('true transparent PNG that still exceeds the limit composites onto '
        'white JPEG', () async {
      final image = img.Image(
        width: 800,
        height: 800,
        format: img.Format.uint16,
        numChannels: 4,
      );
      var seed = 0x5EED;
      for (final pixel in image) {
        seed = (seed * 1664525 + 1013904223) & 0x7FFFFFFF;
        pixel.r = seed & 0xFFFF;
        seed = (seed * 1664525 + 1013904223) & 0x7FFFFFFF;
        pixel.g = seed & 0xFFFF;
        seed = (seed * 1664525 + 1013904223) & 0x7FFFFFFF;
        pixel.b = seed & 0xFFFF;
        pixel.a = 0x8000;
      }
      final bytes = img.encodePng(image);
      final spec = VisionImageSpec.resolve(
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.user,
      );
      expect(
        base64EncodedLength(bytes.length),
        greaterThan(spec.maxBase64Bytes),
      );

      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: bytes,
        target: VisionImageTarget.openAiChat,
        profile: VisionImageProfile.user,
      );

      expect(encoded.mime, 'image/jpeg');
      expect(encoded.wasAlphaFlattened, isTrue);
      expect(encoded.base64Length, lessThanOrEqualTo(spec.maxBase64Bytes));
    });

    test(
      'normalization keeps base64 payload under the per-image limit',
      () async {
        final bmp = _randomBmp(1200, 1200);
        final spec = VisionImageSpec.resolve(
          target: VisionImageTarget.openAiChat,
          profile: VisionImageProfile.user,
        );
        final encoded = await const VisionImageCodec().normalizeBytes(
          bytes: bmp,
          target: VisionImageTarget.openAiChat,
          profile: VisionImageProfile.user,
        );
        expect(encoded.wasPassThrough, isFalse);
        expect(encoded.mime, 'image/jpeg');
        expect(encoded.base64Length, lessThanOrEqualTo(spec.maxBase64Bytes));
        expect(base64EncodedLength(3879731), greaterThan(5033164));
      },
    );

    test('animated GIF decodes only the first frame', () async {
      final first = img.Image(width: 16, height: 12, numChannels: 3);
      img.fill(first, color: img.ColorRgb8(200, 10, 10));
      final second = img.Image(width: 16, height: 12, numChannels: 3);
      img.fill(second, color: img.ColorRgb8(10, 200, 10));
      first.addFrame(second);
      final gif = img.encodeGif(first);

      final encoded = await const VisionImageCodec().normalizeBytes(
        bytes: gif,
        target: VisionImageTarget.responses,
        profile: VisionImageProfile.user,
      );

      expect(encoded.wasPassThrough, isFalse);
      expect(encoded.mime, anyOf('image/jpeg', 'image/png'));
      expect(encoded.width, 16);
      expect(encoded.height, 12);
    });

    test('OCR profile keeps larger PNGs as lossless pass-through', () async {
      final bytes = img.encodePng(_noiseRgbImage(400, 400));
      expect(bytes.length, greaterThan(150 * 1024));
      expect(bytes.length, lessThan(2500 * 1024));

      final ocr = await const VisionImageCodec().normalizeBytes(
        bytes: bytes,
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.ocr,
        modelId: 'claude-sonnet-4-5',
      );
      expect(ocr.wasPassThrough, isTrue);
      expect(ocr.mime, 'image/png');

      final user = await const VisionImageCodec().normalizeBytes(
        bytes: bytes,
        target: VisionImageTarget.claude,
        profile: VisionImageProfile.user,
        modelId: 'claude-sonnet-4-5',
      );
      expect(user.wasPassThrough, isFalse);
      expect(user.mime, 'image/jpeg');
    });
  });

  group('VisionImageCodec guards', () {
    test(
      'rejects images over the 16384 px / 64 MP limit before decoding',
      () async {
        final wide = _pngHeaderOnlyPng(16385, 100);
        await expectLater(
          const VisionImageCodec().normalizeBytes(
            bytes: wide,
            target: VisionImageTarget.responses,
            profile: VisionImageProfile.user,
          ),
          throwsA(
            isA<VisionImageCodecException>().having(
              (e) => e.code,
              'code',
              'image_too_many_pixels',
            ),
          ),
        );

        final huge = _pngHeaderOnlyPng(8500, 8500);
        await expectLater(
          const VisionImageCodec().normalizeBytes(
            bytes: huge,
            target: VisionImageTarget.responses,
            profile: VisionImageProfile.user,
          ),
          throwsA(
            isA<VisionImageCodecException>().having(
              (e) => e.code,
              'code',
              'image_too_many_pixels',
            ),
          ),
        );
      },
    );

    test(
      'HEIC/HEIF passes through for Gemini and fails cleanly elsewhere',
      () async {
        final heic = _ftypBytes('heic', const ['mif1', 'heic']);
        final gemini = await const VisionImageCodec().normalizeBytes(
          bytes: heic,
          target: VisionImageTarget.gemini,
          profile: VisionImageProfile.user,
        );
        expect(gemini.wasPassThrough, isTrue);
        expect(gemini.mime, 'image/heic');
        expect(gemini.width, 0);
        expect(gemini.height, 0);

        await expectLater(
          const VisionImageCodec().normalizeBytes(
            bytes: heic,
            target: VisionImageTarget.claude,
            profile: VisionImageProfile.user,
          ),
          throwsA(
            isA<VisionImageCodecException>().having(
              (e) => e.code,
              'code',
              'image_unsupported_format',
            ),
          ),
        );
        await expectLater(
          const VisionImageCodec().normalizeBytes(
            bytes: heic,
            target: VisionImageTarget.openAiChat,
            profile: VisionImageProfile.user,
          ),
          throwsA(isA<VisionImageCodecException>()),
        );

        final heif = _ftypBytes('mif1', const ['mif1']);
        final geminiHeif = await const VisionImageCodec().normalizeBytes(
          bytes: heif,
          target: VisionImageTarget.gemini,
          profile: VisionImageProfile.ocr,
        );
        expect(geminiHeif.mime, 'image/heif');
        expect(geminiHeif.width, 0);
        expect(geminiHeif.height, 0);

        // Oversized HEIC on a target that allows HEIC pass-through must report
        // a size failure, not an unsupported-format failure.
        final oversized = Uint8List(4 * 1024 * 1024);
        oversized.setRange(0, heic.length, heic);
        await expectLater(
          const VisionImageCodec().normalizeBytes(
            bytes: oversized,
            target: VisionImageTarget.gemini,
            profile: VisionImageProfile.user,
          ),
          throwsA(
            isA<VisionImageCodecException>().having(
              (e) => e.code,
              'code',
              'image_too_large',
            ),
          ),
        );
      },
    );

    test(
      'HEIF sequence brands are detected from magic bytes, not the extension',
      () async {
        final dir = await Directory.systemTemp.createTemp('omnichat_heif_');
        try {
          for (final brand in const ['heim', 'heis', 'hevm', 'hevs']) {
            // Deliberately saved with a .png extension: the codec must trust
            // the ISO-BMFF brand, never the file name.
            final file = File('${dir.path}/$brand.png');
            await file.writeAsBytes(_ftypBytes(brand, ['mif1', brand]));
            final out = await const VisionImageCodec().normalizeFile(
              path: file.path,
              target: VisionImageTarget.gemini,
              profile: VisionImageProfile.user,
            );
            expect(out.mime, 'image/heic', reason: brand);
            expect(out.wasPassThrough, isTrue, reason: brand);
          }
        } finally {
          await dir.delete(recursive: true);
        }
      },
    );

    test(
      'normalizeBytes rejects empty/oversized inputs; override wins',
      () async {
        await expectLater(
          const VisionImageCodec().normalizeBytes(
            bytes: Uint8List(0),
            target: VisionImageTarget.claude,
            profile: VisionImageProfile.user,
          ),
          throwsA(
            isA<VisionImageCodecException>().having(
              (e) => e.code,
              'code',
              'image_unsupported_format',
            ),
          ),
        );

        final small = img.encodePng(_gradientImage(16, 16));
        await expectLater(
          const VisionImageCodec().normalizeBytes(
            bytes: small,
            target: VisionImageTarget.claude,
            profile: VisionImageProfile.user,
            maxRawBytesOverride: 64,
          ),
          throwsA(
            isA<VisionImageCodecException>().having(
              (e) => e.code,
              'code',
              'image_too_large',
            ),
          ),
        );

        final ok = await const VisionImageCodec().normalizeBytes(
          bytes: Uint8List.fromList(small),
          target: VisionImageTarget.claude,
          profile: VisionImageProfile.user,
          maxRawBytesOverride: 20 * 1024 * 1024,
        );
        expect(ok.mime, 'image/png');
      },
    );

    test('rejects corrupt bytes', () async {
      await expectLater(
        const VisionImageCodec().normalizeBytes(
          bytes: Uint8List.fromList(<int>[1, 2, 3, 4, 5]),
          target: VisionImageTarget.claude,
          profile: VisionImageProfile.user,
        ),
        throwsA(
          isA<VisionImageCodecException>().having(
            (e) => e.code,
            'code',
            'image_unsupported_format',
          ),
        ),
      );
    });
  });

  group('ToolImageCodec compatibility layer', () {
    test('delegates primitives and limits', () async {
      final dir = await Directory.systemTemp.createTemp(
        'omnichat_vision_compat_',
      );
      addTearDown(() => dir.delete(recursive: true));
      final path = '${dir.path}${Platform.pathSeparator}small.png';
      final bytes = img.encodePng(_gradientImage(24, 16));
      await File(path).writeAsBytes(bytes);

      // ignore: deprecated_member_use_from_same_package
      final encoded = await const ToolImageCodec().normalize(
        path: path,
        // ignore: deprecated_member_use_from_same_package
        target: ToolImageTarget.claude,
      );
      expect(encoded.mime, 'image/png');
      expect(encoded.wasPassThrough, isTrue);

      // ignore: deprecated_member_use_from_same_package
      expect(ToolImageTarget.claude.maxLongestEdge, 1568);
      // ignore: deprecated_member_use_from_same_package
      expect(ToolImageTarget.gemini.maxLongestEdge, 2048);
      // ignore: deprecated_member_use_from_same_package
      expect(ToolImageTarget.claude.maxImagesPerRequest, 8);
      // ignore: deprecated_member_use_from_same_package
      expect(ToolImageTarget.openAiChat.maxImagesPerRequest, 4);
      // ignore: deprecated_member_use_from_same_package
      expect(ToolImageTarget.openAiChat.maxImagesPerToolMessage, 4);
      // ignore: deprecated_member_use_from_same_package
      expect(ToolImageTarget.claude.maxEncodedBytes, (5033164 ~/ 4) * 3);

      await expectLater(
        // ignore: deprecated_member_use_from_same_package
        const ToolImageCodec().normalize(
          path: path,
          // ignore: deprecated_member_use_from_same_package
          target: ToolImageTarget.claude,
          maxRawBytes: 32,
        ),
        throwsA(
          // ignore: deprecated_member_use_from_same_package
          isA<ToolImageCodecException>().having(
            (e) => e.code,
            'code',
            'image_too_large',
          ),
        ),
      );
      // ignore: deprecated_member_use_from_same_package
      ToolImageCache.clear();
    });
  });
}

// ---------------------------------------------------------------------------
// Test image builders
// ---------------------------------------------------------------------------

img.Image _gradientImage(int width, int height) {
  final image = img.Image(width: width, height: height, numChannels: 3);
  for (final p in image) {
    p.r = (p.x * 255 ~/ (width - 1)).clamp(0, 255);
    p.g = (p.y * 255 ~/ (height - 1)).clamp(0, 255);
    p.b = ((p.x + p.y) * 255 ~/ (width + height - 2)).clamp(0, 255);
  }
  return image;
}

img.Image _noiseRgbImage(int width, int height, {int seed = 0x1234567}) {
  final image = img.Image(width: width, height: height, numChannels: 3);
  var s = seed;
  for (final pixel in image) {
    s = (s * 1664525 + 1013904223) & 0xFFFFFFFF;
    pixel.r = s & 0xFF;
    pixel.g = (s >> 8) & 0xFF;
    pixel.b = (s >> 16) & 0xFF;
  }
  return image;
}

img.Image _noiseRgbaImage(int width, int height, {int seed = 0x1234567}) {
  final image = img.Image(width: width, height: height, numChannels: 4);
  var s = seed;
  for (final pixel in image) {
    s = (s * 1664525 + 1013904223) & 0xFFFFFFFF;
    pixel.r = s & 0xFF;
    pixel.g = (s >> 8) & 0xFF;
    pixel.b = (s >> 16) & 0xFF;
    pixel.a = 255;
  }
  return image;
}

Uint8List _asciiBytes(String value) => Uint8List.fromList(value.codeUnits);

bool _containsAscii(Uint8List haystack, String needle) {
  final n = needle.codeUnits;
  if (n.isEmpty || n.length > haystack.length) return false;
  for (var i = 0; i <= haystack.length - n.length; i++) {
    var ok = true;
    for (var j = 0; j < n.length; j++) {
      if (haystack[i + j] != n[j]) {
        ok = false;
        break;
      }
    }
    if (ok) return true;
  }
  return false;
}

int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      if (crc & 1 != 0) {
        crc = (crc >>> 1) ^ 0xEDB88320;
      } else {
        crc >>>= 1;
      }
    }
  }
  return crc ^ 0xFFFFFFFF;
}

List<int> _pngChunk(String type, List<int> data) {
  final out = BytesBuilder();
  final len = data.length;
  out.add(<int>[
    (len >> 24) & 0xFF,
    (len >> 16) & 0xFF,
    (len >> 8) & 0xFF,
    len & 0xFF,
  ]);
  final typeBytes = type.codeUnits;
  out.add(typeBytes);
  out.add(data);
  final crc = _crc32(<int>[...typeBytes, ...data]);
  out.add(<int>[
    (crc >> 24) & 0xFF,
    (crc >> 16) & 0xFF,
    (crc >> 8) & 0xFF,
    crc & 0xFF,
  ]);
  return out.takeBytes();
}

Uint8List _insertPngChunksAfterIhdr(Uint8List png, List<List<int>> chunks) {
  final out = BytesBuilder();
  out.add(png.sublist(0, 8));
  var offset = 8;
  var inserted = false;
  while (offset + 12 <= png.length) {
    final len =
        (png[offset] << 24) |
        (png[offset + 1] << 16) |
        (png[offset + 2] << 8) |
        png[offset + 3];
    final total = 12 + len;
    if (offset + total > png.length) break;
    out.add(png.sublist(offset, offset + total));
    offset += total;
    if (!inserted) {
      for (final c in chunks) {
        out.add(c);
      }
      inserted = true;
    }
  }
  return out.takeBytes();
}

Uint8List _pngHeaderOnlyPng(int width, int height) {
  final ihdrData = <int>[
    (width >> 24) & 0xFF,
    (width >> 16) & 0xFF,
    (width >> 8) & 0xFF,
    width & 0xFF,
    (height >> 24) & 0xFF,
    (height >> 16) & 0xFF,
    (height >> 8) & 0xFF,
    height & 0xFF,
    8,
    2,
    0,
    0,
    0,
  ];
  final out = BytesBuilder();
  out.add(<int>[137, 80, 78, 71, 13, 10, 26, 10]);
  out.add(_pngChunk('IHDR', ihdrData));
  out.add(_pngChunk('IEND', const <int>[]));
  return out.takeBytes();
}

List<int> _jpegSegment(int marker, List<int> payload) {
  final len = payload.length + 2;
  if (len > 0xFFFF) {
    throw ArgumentError('JPEG segment payload too large');
  }
  return <int>[0xFF, marker, (len >> 8) & 0xFF, len & 0xFF, ...payload];
}

Uint8List _insertJpegSegmentsAfterSoi(
  Uint8List jpeg,
  List<List<int>> segments,
) {
  final out = BytesBuilder();
  out.add(<int>[0xFF, 0xD8]);
  for (final segment in segments) {
    out.add(segment);
  }
  out.add(jpeg.sublist(2));
  return out.takeBytes();
}

Uint8List _withJpegPadding(Uint8List jpeg, int padBytes) {
  final segments = <List<int>>[];
  var remaining = padBytes;
  while (remaining > 0) {
    final n = remaining > 60000 ? 60000 : remaining;
    segments.add(_jpegSegment(0xFE, List<int>.filled(n, 0x41)));
    remaining -= n;
  }
  return _insertJpegSegmentsAfterSoi(jpeg, segments);
}

List<int> _exifOrientationPayload(int orientation) => <int>[
  0x45, 0x78, 0x69, 0x66, 0x00, 0x00, // "Exif\0\0"
  0x49, 0x49, 0x2A, 0x00, 0x08, 0x00, 0x00, 0x00, // II, 42, IFD at 8
  0x01, 0x00, // 1 IFD entry
  0x12, 0x01, // tag 0x0112 (Orientation)
  0x03, 0x00, // type SHORT
  0x01, 0x00, 0x00, 0x00, // count 1
  orientation & 0xFF, 0x00, 0x00, 0x00, // value
  0x00, 0x00, 0x00, 0x00, // next IFD offset
];

Uint8List _appendWebpChunk(Uint8List webp, String fourcc, List<int> payload) {
  final out = BytesBuilder();
  out.add(webp);
  out.add(fourcc.codeUnits);
  final len = payload.length;
  out.add(<int>[
    len & 0xFF,
    (len >> 8) & 0xFF,
    (len >> 16) & 0xFF,
    (len >> 24) & 0xFF,
  ]);
  out.add(payload);
  if (payload.length.isOdd) out.addByte(0);
  final result = out.takeBytes();
  final riffSize = result.length - 8;
  result[4] = riffSize & 0xFF;
  result[5] = (riffSize >> 8) & 0xFF;
  result[6] = (riffSize >> 16) & 0xFF;
  result[7] = (riffSize >> 24) & 0xFF;
  return result;
}

Uint8List _ftypBytes(String majorBrand, List<String> compatible) {
  final payload = BytesBuilder();
  payload.add(majorBrand.codeUnits);
  payload.add(<int>[0, 0, 0, 0]);
  for (final brand in compatible) {
    payload.add(brand.codeUnits);
  }
  final bytes = payload.takeBytes();
  final size = 8 + bytes.length;
  final out = BytesBuilder();
  out.add(<int>[
    (size >> 24) & 0xFF,
    (size >> 16) & 0xFF,
    (size >> 8) & 0xFF,
    size & 0xFF,
  ]);
  out.add('ftyp'.codeUnits);
  out.add(bytes);
  return out.takeBytes();
}

Uint8List _randomBmp(int width, int height) {
  final rowSize = ((width * 3 + 3) ~/ 4) * 4;
  final pixelBytes = rowSize * height;
  final fileSize = 54 + pixelBytes;
  final out = Uint8List(fileSize);
  final bd = ByteData.sublistView(out);
  out[0] = 0x42;
  out[1] = 0x4D;
  bd.setUint32(2, fileSize, Endian.little);
  bd.setUint32(10, 54, Endian.little);
  bd.setUint32(14, 40, Endian.little);
  bd.setInt32(18, width, Endian.little);
  bd.setInt32(22, height, Endian.little);
  bd.setUint16(26, 1, Endian.little);
  bd.setUint16(28, 24, Endian.little);
  bd.setUint32(30, 0, Endian.little);
  bd.setUint32(34, pixelBytes, Endian.little);
  var seed = 0x1234567;
  for (var y = 0; y < height; y++) {
    final rowStart = 54 + y * rowSize;
    for (var x = 0; x < width; x++) {
      seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF;
      out[rowStart + x * 3] = seed & 0xFF;
      out[rowStart + x * 3 + 1] = (seed >> 8) & 0xFF;
      out[rowStart + x * 3 + 2] = (seed >> 16) & 0xFF;
    }
  }
  return out;
}
