import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, dynamic> load(String locale) =>
      jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
          as Map<String, dynamic>;

  test('all four locales expose the same sketch keys', () {
    final en = load('en');
    final required = <String>[
      'sketchTooltip',
      'sketchTitle',
      'sketchInsert',
      'sketchCancel',
      'sketchDiscardTitle',
      'sketchDiscardBody',
      'sketchDiscardConfirm',
      'sketchUndo',
      'sketchRedo',
      'sketchClear',
      'sketchClearConfirmTitle',
      'sketchClearConfirmBody',
      'sketchPaper',
      'sketchPaperSquare',
      'sketchPaper4x3',
      'sketchPaper3x4',
      'sketchPaper16x9',
      'sketchPaper9x16',
      'sketchPaperFit',
      'sketchBackground',
      'sketchBackgroundPick',
      'sketchBackgroundRemove',
      'sketchBackgroundDecodeFailed',
      'sketchBackgroundTooLarge',
      'sketchToolPen',
      'sketchToolMarker',
      'sketchToolFlat',
      'sketchToolCalligraphy',
      'sketchToolHighlighter',
      'sketchToolDashed',
      'sketchToolEraser',
      'sketchToolText',
      'sketchToolSelect',
      'sketchWidth',
      'sketchCustomColor',
      'sketchTextHint',
      'sketchTextConfirm',
      'sketchDeleteSelection',
      'sketchCanvasLabel',
      'sketchEmptyHint',
      'sketchAnnotateHint',
      'sketchExporting',
      'sketchCanvasFull',
      'sketchExportFailed',
      'sketchExportTooLarge',
      'sketchSaveFailed',
      'sketchAnnotateTooltip',
      'sketchAnnotateUnsupported',
      'sketchChangePaperConfirmTitle',
      'sketchChangePaperConfirmBody',
      'sketchChangePaperConfirm',
      'sketchToolCrop',
      'sketchCropTitle',
      'sketchCropApply',
      'sketchCropReset',
      'sketchCropRatioFree',
      'sketchCropRatioOriginal',
      'sketchWidthThin',
      'sketchWidthMedium',
      'sketchWidthThick',
    ];
    for (final key in required) {
      expect(en[key], isA<String>(), reason: 'en.$key');
      expect((en[key] as String).trim(), isNotEmpty, reason: 'en.$key');
    }
    final enSketchKeys = en.keys
        .where((k) => k.startsWith('sketch') && !k.startsWith('@'))
        .toSet();
    expect(enSketchKeys, required.toSet());
    for (final locale in <String>['zh', 'zh_Hans', 'zh_Hant']) {
      final other = load(locale);
      final otherKeys = other.keys
          .where((k) => k.startsWith('sketch') && !k.startsWith('@'))
          .toSet();
      expect(otherKeys, enSketchKeys, reason: locale);
      for (final key in required) {
        expect(
          (other[key] as String?)?.trim(),
          isNotEmpty,
          reason: '$locale.$key',
        );
      }
    }
  });

  test('sketchSaveFailed keeps the {error} placeholder', () {
    for (final locale in <String>['en', 'zh', 'zh_Hans', 'zh_Hant']) {
      expect(load(locale)['sketchSaveFailed'], contains('{error}'));
    }
    expect(load('en')['@sketchSaveFailed'], isNotNull);
  });

  test('zh_Hant uses the agreed Taiwan terms', () {
    final hant = load('zh_Hant');
    expect(hant['sketchTooltip'], '草圖');
    expect(hant['sketchToolHighlighter'], '螢光筆');
    expect(hant['sketchToolMarker'], '麥克筆');
    expect(hant['sketchUndo'], '復原');
    expect(hant['sketchToolCrop'], '裁切');
    expect(hant['sketchToolPen'], '鋼筆');
    expect(hant['sketchToolCalligraphy'], '毛筆');
    expect(hant['sketchPaper'], '畫布');
  });
}
