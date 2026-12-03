import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/chat/compression/compression_prompts.dart';
import 'package:OmniChat/features/model/widgets/compress_template_sheet.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

Future<void> _openSheet(
  WidgetTester tester, {
  required String customTemplate,
  required String? templateId,
  required Future<void> Function(String customTemplate, String? templateId)
  onSave,
  Future<void> Function()? onReset,
}) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => CompressTemplateSheet(
                initialCustomTemplate: customTemplate,
                initialTemplateId: templateId,
                onSave: onSave,
                onReset: onReset ?? () async {},
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

TextField _editor(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField));

Future<void> _save(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Save'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'opens with the general built-in template and saves it as built-in',
    (tester) async {
      String? savedCustom;
      String? savedTemplate;

      await _openSheet(
        tester,
        customTemplate: '',
        templateId: null,
        onSave: (custom, template) async {
          savedCustom = custom;
          savedTemplate = template;
        },
      );

      expect(
        _editor(tester).controller!.text.startsWith('## Objective'),
        isTrue,
      );
      expect(_editor(tester).controller!.text, contains('## Next Steps'));
      expect(find.text('General'), findsOneWidget);

      await tester.tap(find.text('Code & Agent'));
      await tester.pumpAndSettle();
      expect(
        _editor(tester).controller!.text,
        contains('## Tool Results & Artifacts'),
      );

      await _save(tester);
      expect(savedCustom, '');
      expect(savedTemplate, 'code_agent');
    },
  );

  testWidgets('tapping the highlighted template pins it when auto is active', (
    tester,
  ) async {
    String? savedTemplate;

    await _openSheet(
      tester,
      customTemplate: '',
      templateId: null,
      onSave: (_, template) async {
        savedTemplate = template;
      },
    );

    await tester.tap(find.text('General'));
    await tester.pumpAndSettle();
    await _save(tester);
    expect(savedTemplate, kCompressionTemplateGeneral);
  });

  testWidgets(
    'saving untouched built-in text keeps automatic template selection',
    (tester) async {
      String? savedCustom;
      String? savedTemplate;

      await _openSheet(
        tester,
        customTemplate: '',
        templateId: null,
        onSave: (custom, template) async {
          savedCustom = custom;
          savedTemplate = template;
        },
      );

      await _save(tester);
      expect(savedCustom, '');
      expect(savedTemplate, isNull);
    },
  );

  testWidgets(
    'custom text is preserved until a base-template switch is confirmed',
    (tester) async {
      String? savedCustom;
      String? savedTemplate;

      await _openSheet(
        tester,
        customTemplate: 'CUSTOM BODY',
        templateId: null,
        onSave: (custom, template) async {
          savedCustom = custom;
          savedTemplate = template;
        },
      );

      expect(_editor(tester).controller!.text, 'CUSTOM BODY');

      await tester.tap(find.text('Code & Agent'));
      await tester.pumpAndSettle();
      expect(find.text('Replace current template?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(_editor(tester).controller!.text, 'CUSTOM BODY');

      await tester.tap(find.text('Code & Agent'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replace'));
      await tester.pumpAndSettle();
      expect(
        _editor(tester).controller!.text,
        contains('## Tool Results & Artifacts'),
      );

      await _save(tester);
      expect(savedCustom, '');
      expect(savedTemplate, 'code_agent');
    },
  );

  testWidgets('reset clears the override and restores the built-in body', (
    tester,
  ) async {
    var resetCalled = false;

    await _openSheet(
      tester,
      customTemplate: 'CUSTOM BODY',
      templateId: kCompressionTemplateCodeAgent,
      onSave: (_, __) async {},
      onReset: () async {
        resetCalled = true;
      },
    );

    await tester.ensureVisible(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(resetCalled, isTrue);
    expect(
      _editor(tester).controller!.text,
      contains('## Tool Results & Artifacts'),
    );
  });

  testWidgets('saving edited text keeps it as a custom template', (
    tester,
  ) async {
    String? savedCustom;
    String? savedTemplate;

    await _openSheet(
      tester,
      customTemplate: 'CUSTOM BODY',
      templateId: kCompressionTemplateGeneral,
      onSave: (custom, template) async {
        savedCustom = custom;
        savedTemplate = template;
      },
    );

    await _save(tester);
    expect(savedCustom, 'CUSTOM BODY');
    expect(savedTemplate, kCompressionTemplateGeneral);
  });
}
