import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'package:OmniChat/core/services/api/vision_image_codec.dart';
import 'package:OmniChat/core/services/mcp/mcp_screenshot_store.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getApplicationCachePath() async => '$path/cache';

  @override
  Future<String?> getTemporaryPath() async => '$path/tmp';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late PathProviderPlatform previous;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat_mcp_shots_');
    previous = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
  });

  tearDown(() async {
    PathProviderPlatform.instance = previous;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Directory shotsDir() => Directory('${tempDir.path}/cache/mcp_screenshots');

  group('McpScreenshotStore.save', () {
    test('writes decodable payloads under the app cache dir (.png)', () async {
      final bytes = utf8.encode('fake-png-bytes');
      final path = await McpScreenshotStore.save(
        mimeType: 'image/png',
        base64Data: base64.encode(bytes),
      );

      expect(path, isNotNull);
      final file = File(path!);
      expect(await file.exists(), isTrue);
      expect(await file.parent.path, shotsDir().path);
      expect(file.path.endsWith('.png'), isTrue);
      expect(await file.readAsBytes(), bytes);
    });

    test('maps jpeg mime to the .jpg extension', () async {
      final path = await McpScreenshotStore.save(
        mimeType: 'image/jpeg',
        base64Data: base64.encode(utf8.encode('jpeg-bytes')),
      );
      expect(path, isNotNull);
      expect(File(path!).path.endsWith('.jpg'), isTrue);
    });

    test('accepts an explicit target directory', () async {
      final target = Directory('${tempDir.path}/custom');
      final path = await McpScreenshotStore.save(
        mimeType: 'image/webp',
        base64Data: base64.encode(utf8.encode('webp')),
        into: target,
      );
      expect(path, isNotNull);
      expect(File(path!).path.startsWith(target.path), isTrue);
      expect(File(path).path.endsWith('.webp'), isTrue);
    });

    test('invalid or empty payloads return null instead of throwing', () async {
      expect(
        await McpScreenshotStore.save(
          mimeType: 'image/png',
          base64Data: 'not-base64!!!',
        ),
        isNull,
      );
      expect(
        await McpScreenshotStore.save(mimeType: 'image/png', base64Data: ''),
        isNull,
      );
      expect(
        await McpScreenshotStore.save(
          mimeType: 'image/png',
          base64Data: base64.encode(<int>[]),
        ),
        isNull,
      );
    });
  });

  group('McpScreenshotStore.prune', () {
    test('keeps only the newest files', () async {
      await shotsDir().create(recursive: true);
      for (var i = 0; i < 5; i++) {
        final f = File('${shotsDir().path}/shot_$i.png');
        await f.writeAsString('x$i');
        await f.setLastModified(DateTime(2026, 1, 1).add(Duration(days: i)));
      }
      await McpScreenshotStore.prune(keep: 2);

      final remaining = shotsDir()
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .toSet();
      expect(remaining, hasLength(2));
      expect(remaining, containsAll(<String>['shot_3.png', 'shot_4.png']));
    });

    test('missing directory is a no-op', () async {
      await McpScreenshotStore.prune(keep: 2);
      expect(shotsDir().existsSync(), isFalse);
    });
  });

  group('McpScreenshotStore hardening', () {
    test('oversized base64 is rejected before decode', () async {
      // One KB over the shared 12 MB raw ceiling (converted to base64 chars).
      final charCount =
          ((VisionImageCodec.defaultMaxRawBytes + 1024) * 4 ~/ 3) + 8;
      final payload = 'A' * charCount;

      final path = await McpScreenshotStore.save(
        mimeType: 'image/png',
        base64Data: payload,
        into: shotsDir(),
      );

      expect(path, isNull);
      expect(
        shotsDir().existsSync()
            ? shotsDir().listSync().whereType<File>().toList()
            : const <File>[],
        isEmpty,
      );
    });

    test('a valid write leaves no .tmp behind', () async {
      final path = await McpScreenshotStore.save(
        mimeType: 'image/png',
        base64Data: base64.encode(utf8.encode('ok')),
      );
      expect(path, isNotNull);
      final leftovers = shotsDir()
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.tmp'))
          .toList();
      expect(leftovers, isEmpty);
    });

    test('failed writes return null instead of throwing', () async {
      final blocker = File('${tempDir.path}/blocked');
      await blocker.writeAsString('x');
      final path = await McpScreenshotStore.save(
        mimeType: 'image/png',
        base64Data: base64.encode(utf8.encode('ok')),
        into: Directory(blocker.path),
      );
      expect(path, isNull);
    });

    test('prune deletes stale .tmp but keeps fresh .tmp and finals', () async {
      await shotsDir().create(recursive: true);
      final stale = File('${shotsDir().path}/stale.png.tmp');
      final fresh = File('${shotsDir().path}/fresh.png.tmp');
      final kept = File('${shotsDir().path}/shot.png');
      await stale.writeAsString('stale');
      await fresh.writeAsString('fresh');
      await kept.writeAsString('kept');
      await stale.setLastModified(
        DateTime.now().subtract(const Duration(minutes: 10)),
      );
      await fresh.setLastModified(DateTime.now());

      await McpScreenshotStore.prune(into: shotsDir());

      expect(await stale.exists(), isFalse);
      expect(await fresh.exists(), isTrue);
      expect(await kept.exists(), isTrue);
    });

    test('total byte cap evicts the oldest until it fits', () async {
      await shotsDir().create(recursive: true);
      for (var i = 0; i < 3; i++) {
        final file = File('${shotsDir().path}/shot_$i.png');
        await file.writeAsBytes(Uint8List(100));
        await file.setLastModified(DateTime(2026, 1, 1).add(Duration(days: i)));
      }

      await McpScreenshotStore.prune(
        keep: 40,
        maxTotalBytesLimit: 150,
        into: shotsDir(),
      );

      final names = shotsDir()
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .toSet();
      expect(names, {'shot_2.png'});
    });

    test('concurrent prunes on one directory serialize and complete', () async {
      await shotsDir().create(recursive: true);
      for (var i = 0; i < 6; i++) {
        final file = File('${shotsDir().path}/shot_$i.png');
        await file.writeAsString('x$i');
        await file.setLastModified(DateTime(2026, 1, 1).add(Duration(days: i)));
      }

      await Future.wait(<Future<void>>[
        McpScreenshotStore.prune(keep: 2, into: shotsDir()),
        McpScreenshotStore.prune(keep: 2, into: shotsDir()),
      ]);

      final remaining = shotsDir().listSync().whereType<File>().toList();
      expect(remaining, hasLength(2));
    });

    test('different target directories prune independently', () async {
      final dirA = Directory('${tempDir.path}/a');
      final dirB = Directory('${tempDir.path}/b');
      for (final dir in [dirA, dirB]) {
        await dir.create(recursive: true);
        for (var i = 0; i < 4; i++) {
          final file = File('${dir.path}/shot_$i.png');
          await file.writeAsString('x$i');
          await file.setLastModified(
            DateTime(2026, 1, 1).add(Duration(days: i)),
          );
        }
      }

      await Future.wait(<Future<void>>[
        McpScreenshotStore.prune(keep: 1, into: dirA),
        McpScreenshotStore.prune(keep: 3, into: dirB),
      ]);

      expect(dirA.listSync().whereType<File>(), hasLength(1));
      expect(dirB.listSync().whereType<File>(), hasLength(3));
    });
  });
}
