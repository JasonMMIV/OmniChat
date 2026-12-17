// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/services/model_catalog/model_catalog.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog_service.dart';
import 'package:OmniChat/main.dart';

/// Keeps the smoke test off the network: the real service opens sockets from
/// the first-frame freshness check, which would leave pending timers behind
/// `testWidgets`.
class _NoNetworkModelCatalogService extends ModelCatalogService {
  @override
  Future<void> ensureLoaded() async {}

  @override
  Future<ModelCatalog?> refreshIfStale({
    int days = 30,
    http.Client? client,
  }) async => null;
}

void main() {
  testWidgets('OmniChat app builds', (WidgetTester tester) async {
    // SettingsProvider._load 會讀 prefs + secure storage；未 mock 的
    // platform channel 在測試中永不回傳（背景卡住 _load）。
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final previousCatalog = ModelCatalogService.instance;
    ModelCatalogService.instance = _NoNetworkModelCatalogService();
    addTearDown(() => ModelCatalogService.instance = previousCatalog);
    await tester.pumpWidget(const MyApp(enableUpdateCheck: false));

    expect(find.byType(MaterialApp), findsOneWidget);
    // The first-frame catalog freshness check is deferred by one zero-delay
    // timer; `pump()` without a duration does not advance the fake clock, so
    // step it once to fire that timer before teardown.
    await tester.pump(const Duration(milliseconds: 1));
  });
}
