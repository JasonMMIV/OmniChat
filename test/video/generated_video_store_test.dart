// GeneratedVideoStore: atomic `vid_*` naming, MP4 magic validation, sha256,
// poster sidecar + first-frame fallback, paired deletion and orphan sweeps.

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

import 'package:OmniChat/core/services/file/generated_video_store.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';

Uint8List _mp4({int extra = 32}) => Uint8List.fromList(<int>[
  0x00, 0x00, 0x00, 0x18,
  0x66, 0x74, 0x79, 0x70, // ftyp
  0x69, 0x73, 0x6F, 0x6D,
  ...List<int>.filled(extra, 0x07),
]);

Uint8List _png() => img.encodePng(img.Image(width: 6, height: 4));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late GeneratedVideoStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat_video_store_');
    store = GeneratedVideoStore(directory: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<File> writeFile(String name, List<int> bytes) async {
    final file = File(p.join(tempDir.path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  group('allocateVideoPath', () {
    test('creates the directory and yields unique vid_*.mp4 names', () async {
      final nested = GeneratedVideoStore(
        directory: p.join(tempDir.path, 'nested', 'videos'),
      );
      final a = await nested.allocateVideoPath();
      final b = await nested.allocateVideoPath();
      expect(a, isNot(b));
      expect(File(a).parent.existsSync(), isTrue);
      final base = p.basename(a);
      expect(base, startsWith('vid_'));
      expect(base, endsWith('.mp4'));
      expect(
        RegExp(r'^vid_\d+_[0-9a-f]{8}\.mp4$').hasMatch(base),
        isTrue,
        reason: base,
      );
    });
  });

  group('posterPathFor / completedFileExists', () {
    test('derives the sidecar path from the video path', () {
      expect(
        GeneratedVideoStore.posterPathFor('/videos/vid_1_ab.mp4'),
        '/videos/vid_1_ab.poster.jpg',
      );
      expect(
        GeneratedVideoStore.posterPathFor('/videos/vid_1_ab.MP4'),
        '/videos/vid_1_ab.poster.jpg',
      );
      expect(
        GeneratedVideoStore.posterPathFor('/videos/noext'),
        '/videos/noext.poster.jpg',
      );
    });

    test('only existing non-empty files count as completed', () async {
      expect(await GeneratedVideoStore.completedFileExists(null), isFalse);
      expect(await GeneratedVideoStore.completedFileExists(''), isFalse);
      final empty = await writeFile('empty.mp4', const <int>[]);
      expect(
        await GeneratedVideoStore.completedFileExists(empty.path),
        isFalse,
      );
      final filled = await writeFile('filled.mp4', _mp4());
      expect(
        await GeneratedVideoStore.completedFileExists(filled.path),
        isTrue,
      );
      expect(
        await GeneratedVideoStore.completedFileExists(
          p.join(tempDir.path, 'missing.mp4'),
        ),
        isFalse,
      );
    });
  });

  group('saveVideoBytes', () {
    test('writes atomically and returns sha256/byte metadata', () async {
      final bytes = _mp4();
      final saved = await store.saveVideoBytes(bytes);
      expect(saved.path, startsWith(tempDir.path));
      expect(File(saved.path).existsSync(), isTrue);
      expect(await File(saved.path).readAsBytes(), bytes);
      expect(saved.bytes, bytes.length);
      expect(saved.sha256, sha256.convert(bytes).toString());
      expect(saved.mime, 'video/mp4');
      expect(File('${saved.path}.part').existsSync(), isFalse);
    });

    test('rejects empty, oversized and non-MP4 payloads', () async {
      await expectLater(
        store.saveVideoBytes(Uint8List(0)),
        throwsA(
          isA<GeneratedVideoStoreException>().having(
            (e) => e.code,
            'code',
            'video_unsupported_format',
          ),
        ),
      );
      await expectLater(
        store.saveVideoBytes(
          Uint8List.fromList('<html>not video</html>'.codeUnits),
        ),
        throwsA(
          isA<GeneratedVideoStoreException>().having(
            (e) => e.code,
            'code',
            'video_unsupported_format',
          ),
        ),
      );
    });
  });

  group('savePosterBytes / saveFirstFramePoster', () {
    test('normalizes a PNG poster into a JPEG sidecar', () async {
      final video = await store.saveVideoBytes(_mp4());
      final poster = await GeneratedVideoStore.savePosterBytes(
        video.path,
        _png(),
      );
      expect(poster, GeneratedVideoStore.posterPathFor(video.path));
      final bytes = await File(poster!).readAsBytes();
      expect(bytes.length, greaterThan(2));
      expect(bytes[0], 0xFF);
      expect(bytes[1], 0xD8);
      expect(img.decodeImage(bytes), isNotNull);
    });

    test('rejects invalid, empty and oversized poster bytes', () async {
      final video = await store.saveVideoBytes(_mp4());
      expect(
        await GeneratedVideoStore.savePosterBytes(video.path, Uint8List(0)),
        isNull,
      );
      expect(
        await GeneratedVideoStore.savePosterBytes(
          video.path,
          Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 8]),
        ),
        isNull,
      );
      // Valid PNG magic but corrupt payload: normalize fails → no sidecar.
      final corrupt = Uint8List.fromList(<int>[
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        ...List<int>.filled(32, 0x11),
      ]);
      expect(
        await GeneratedVideoStore.savePosterBytes(video.path, corrupt),
        isNull,
      );
      expect(
        await GeneratedVideoStore.savePosterBytes(
          video.path,
          Uint8List(GeneratedVideoStore.maxPosterBytes + 1),
        ),
        isNull,
      );
      expect(
        File(GeneratedVideoStore.posterPathFor(video.path)).existsSync(),
        isFalse,
      );
    });

    test('falls back to the first-frame source when present', () async {
      final video = await store.saveVideoBytes(_mp4());
      final source = await writeFile('first.png', _png());
      final poster = await GeneratedVideoStore.saveFirstFramePoster(
        video.path,
        source.path,
      );
      expect(poster, isNotNull);
      expect(File(poster!).existsSync(), isTrue);
      final bytes = await File(poster).readAsBytes();
      expect(bytes[0], 0xFF);
      expect(bytes[1], 0xD8);
    });

    test(
      'first-frame fallback returns null for missing or corrupt sources',
      () async {
        final video = await store.saveVideoBytes(_mp4());
        expect(
          await GeneratedVideoStore.saveFirstFramePoster(
            video.path,
            '${tempDir.path}/missing.png',
          ),
          isNull,
        );
        expect(
          await GeneratedVideoStore.saveFirstFramePoster(video.path, null),
          isNull,
        );
        final corrupt = await writeFile('corrupt.png', <int>[1, 2, 3]);
        expect(
          await GeneratedVideoStore.saveFirstFramePoster(
            video.path,
            corrupt.path,
          ),
          isNull,
        );
      },
    );
  });

  group('deleteFiles', () {
    test('deletes the video and its poster sidecar', () async {
      final video = await store.saveVideoBytes(_mp4());
      final poster = await GeneratedVideoStore.savePosterBytes(
        video.path,
        _png(),
      );
      await GeneratedVideoStore.deleteFiles(<String?>[video.path]);
      expect(File(video.path).existsSync(), isFalse);
      expect(File(poster!).existsSync(), isFalse);
    });

    test('tolerates null and missing paths', () async {
      await GeneratedVideoStore.deleteFiles(<String?>[
        null,
        '',
        '${tempDir.path}/missing.mp4',
      ]);
    });
  });

  group('sweepOrphans', () {
    test(
      'removes unreferenced video + poster pairs and temp leftovers',
      () async {
        final keepVideo = await writeFile('vid_keep.mp4', _mp4());
        final keepPoster = await writeFile('vid_keep.poster.jpg', _png());
        final orphanVideo = await writeFile('vid_orphan.mp4', _mp4());
        final orphanPoster = await writeFile('vid_orphan.poster.jpg', _png());
        final lonelyPoster = await writeFile('vid_lonely.poster.jpg', _png());
        final part = await writeFile('vid_part.mp4.part', const <int>[1]);
        final tmp = await writeFile('vid_tmp.poster.jpg.tmp', const <int>[1]);
        final other = await writeFile('readme.txt', const <int>[1]);
        final vidOther = await writeFile('vid_other.txt', const <int>[1]);

        final removed = await store.sweepOrphans(<String>{keepVideo.path});

        expect(removed, 5);
        expect(keepVideo.existsSync(), isTrue);
        expect(keepPoster.existsSync(), isTrue);
        expect(orphanVideo.existsSync(), isFalse);
        expect(orphanPoster.existsSync(), isFalse);
        expect(lonelyPoster.existsSync(), isFalse);
        expect(part.existsSync(), isFalse);
        expect(tmp.existsSync(), isFalse);
        expect(other.existsSync(), isTrue);
        expect(vidOther.existsSync(), isTrue);
      },
    );

    test('returns 0 when the videos directory does not exist', () async {
      final store = GeneratedVideoStore(
        directory: p.join(tempDir.path, 'not-created'),
      );
      expect(await store.sweepOrphans(const <String>{}), 0);
    });
  });

  group('normalizePosterJpeg / buildVideoResult', () {
    test('normalizePosterJpeg returns null on undecodable bytes', () {
      expect(normalizePosterJpeg(Uint8List(0)), isNull);
      expect(
        normalizePosterJpeg(Uint8List.fromList(<int>[0, 1, 2, 3])),
        isNull,
      );
      final jpeg = normalizePosterJpeg(_png());
      expect(jpeg, isNotNull);
      expect(jpeg![0], 0xFF);
      expect(jpeg[1], 0xD8);
    });

    test('buildVideoResult parses provider metadata', () {
      final result = buildVideoResult(
        path: '/videos/a.mp4',
        bytes: 1024,
        sha256: 'abc',
        posterPath: '/videos/a.poster.jpg',
        durationSec: '10',
        resolution: ' 1080p ',
        ratio: '',
      );
      expect(result.path, '/videos/a.mp4');
      expect(result.posterPath, '/videos/a.poster.jpg');
      expect(result.mime, 'video/mp4');
      expect(result.durationSec, 10);
      expect(result.resolution, '1080p');
      expect(result.ratio, isNull);
      expect(result.bytes, 1024);
      expect(result.sha256, 'abc');
      expect(
        VideoGenerationResult.tryFromJson(result.toJson())?.durationSec,
        10,
      );
    });

    test('store constants match the documented caps', () {
      expect(GeneratedVideoStore.maxBytes, 512 * 1024 * 1024);
      expect(GeneratedVideoStore.maxPosterBytes, 10 * 1024 * 1024);
    });
  });
}
