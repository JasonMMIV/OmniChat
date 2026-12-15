// Collapsed tool-card thumbnail gating regression test:
//
// `file_view_image` (and `generate_image`) must NOT paint the 32px
// `_ToolImageThumb` on the collapsed card row — the generated image already
// renders inline in the assistant bubble and the viewed image is only shown in
// the tool detail dialog. Helper cards (`spawn_subagent`) keep the thumbnail
// plus the `+N` count for multiple generated images.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/chat/widgets/chat_message_widget.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

/// 1x1 transparent PNG.
const String _onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=';

class _StubSettings extends ChangeNotifier implements SettingsProvider {
  @override
  bool get sendToolImages => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _wrap(ToolUIPart part) {
  return ChangeNotifierProvider<SettingsProvider>.value(
    value: _StubSettings(),
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: buildToolCallItemForTest(part: part)),
    ),
  );
}

void main() {
  testWidgets('file_view_image collapsed card renders no thumbnail', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('omni_card_thumb_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final file = File('${dir.path}${Platform.pathSeparator}shot.png')
      ..writeAsBytesSync(base64Decode(_onePixelPng));

    await tester.pumpWidget(
      _wrap(
        ToolUIPart(
          id: 'call-view',
          toolName: 'file_view_image',
          arguments: const <String, dynamic>{'path': 'shot.png'},
          content: '[image:${file.path}]\nFormat: PNG; Size: 1 KB',
          imagePath: file.path,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Image), findsNothing);
  });

  testWidgets('spawn_subagent keeps its generated-image thumbnail and +N', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('omni_card_thumb_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final file = File('${dir.path}${Platform.pathSeparator}gen_1.png')
      ..writeAsBytesSync(base64Decode(_onePixelPng));

    await tester.pumpWidget(
      _wrap(
        ToolUIPart(
          id: 'call-spawn',
          toolName: 'spawn_subagent',
          arguments: const <String, dynamic>{'agent': 'explore'},
          generatedImagePath: file.path,
          generatedImageCount: 3,
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
  });
}
