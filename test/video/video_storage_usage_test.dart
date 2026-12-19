// Storage usage statistics: generated videos and poster sidecars belong to the
// dedicated `videos` category (never `other`) and settings can show them.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/storage/storage_usage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory appDir;
  late Directory cacheDir;

  setUp(() async {
    appDir = await Directory.systemTemp.createTemp('omnichat_usage_app_');
    cacheDir = await Directory.systemTemp.createTemp('omnichat_usage_cache_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          switch (call.method) {
            case 'getApplicationSupportDirectory':
            case 'getApplicationDocumentsDirectory':
              return appDir.path;
            case 'getApplicationCacheDirectory':
              return cacheDir.path;
            case 'getTemporaryDirectory':
              return cacheDir.path;
          }
          return null;
        });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    for (final dir in <Directory>[appDir, cacheDir]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });

  test(
    'counts generated videos and posters under the videos category',
    () async {
      final videosDir = Directory('${appDir.path}/videos');
      await videosDir.create(recursive: true);
      await File('${videosDir.path}/vid_1.mp4')
          .writeAsBytes(List<int>.filled(100, 1));
      await File('${videosDir.path}/vid_1.poster.jpg')
          .writeAsBytes(List<int>.filled(20, 2));
      final imagesDir = Directory('${appDir.path}/images');
      await imagesDir.create(recursive: true);
      await File('${imagesDir.path}/img.png')
          .writeAsBytes(List<int>.filled(10, 3));

      final report = await StorageUsageService.computeReport();
      final videos = report.categories.firstWhere(
        (c) => c.key == StorageUsageCategoryKey.videos,
      );
      expect(videos.stats.fileCount, 2);
      expect(videos.stats.bytes, 120);

      final images = report.categories.firstWhere(
        (c) => c.key == StorageUsageCategoryKey.images,
      );
      expect(images.stats.bytes, 10);

      expect(
        report.categories.any((c) => c.key == StorageUsageCategoryKey.other),
        isFalse,
      );
      expect(report.totalBytes, greaterThanOrEqualTo(130));
      expect(
        StorageUsageCategoryKey.values,
        contains(StorageUsageCategoryKey.videos),
      );
    },
  );
}
