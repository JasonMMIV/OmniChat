import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/pricing/pricing_cache_store.dart';

void main() {
  late Directory cacheDir;
  late Directory baseDir;

  setUp(() async {
    baseDir = await Directory.systemTemp.createTemp('omnichat_pricing_cache_');
    cacheDir = Directory('${baseDir.path}/cache');
    await cacheDir.create(recursive: true);
  });

  tearDown(() async {
    if (await baseDir.exists()) {
      await baseDir.delete(recursive: true);
    }
  });

  test('writes atomically and reads back the cache entry', () async {
    final store = PricingCacheStore(
      fileName: 'tokenrouter_v1.json',
      cacheDirectoryLoader: () async => cacheDir,
    );
    final fetchedAt = DateTime.utc(2026, 12, 18, 4, 20, 35);
    await store.write(
      sourceUrl: 'https://api.tokenrouter.com/api/pricing',
      fetchedAt: fetchedAt,
      etag: '"v1"',
      data: <String, dynamic>{
        'models': <String, dynamic>{
          'm': <String, dynamic>{
            'supported': true,
            'rates': <String, dynamic>{'input': 2},
          },
        },
      },
    );

    final file = File('${cacheDir.path}/pricing/tokenrouter_v1.json');
    expect(await file.exists(), isTrue);
    expect(await File('${file.path}.tmp').exists(), isFalse);

    final entry = await store.read();
    expect(entry, isNotNull);
    expect(entry!.schemaVersion, 1);
    expect(entry.fetchedAt, fetchedAt);
    expect(entry.etag, '"v1"');
    expect(entry.data['models'], isA<Map>());
  });

  test('ignores schema mismatches and malformed files', () async {
    final dir = Directory('${cacheDir.path}/pricing');
    await dir.create(recursive: true);
    await File('${dir.path}/bad.json').writeAsString('{"schemaVersion":99}');
    final store = PricingCacheStore(
      fileName: 'bad.json',
      schemaVersion: 1,
      cacheDirectoryLoader: () async => cacheDir,
    );
    expect(await store.read(), isNull);

    await File('${dir.path}/bad.json').writeAsString('not json');
    expect(await store.read(), isNull);
  });
}
