import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/features/chat/widgets/generated_images_inline.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

/// 1x1 transparent PNG.
const String _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

void main() {
  testWidgets('renders one image per generated path', (tester) async {
    // Synchronous I/O: real async file futures never complete inside a
    // widget test's fake-async zone.
    final dir = Directory.systemTemp.createTempSync('omni_generated_inline_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final file = File('${dir.path}${Platform.pathSeparator}gen.png')
      ..writeAsBytesSync(base64Decode(_onePixelPng));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: GeneratedImagesInline(paths: <String>[file.path, file.path]),
        ),
      ),
    );

    expect(find.byType(Image), findsNWidgets(2));
  });
}
