// SubagentOutcome.generated_images contract (plan §7.4.4 / §11.7).
//
// A helper's `generate_image` results travel to the parent model as:
//   1. `generated_images` inside the subagent_result JSON, capped at 4;
//   2. trailing `[image:<path>]` marker lines OUTSIDE the summary, so the
//      parent's ToolImagePlan can attach them via the exact-path ledger.
//
// The summary body itself still runs through `replaceSubagentImageMarkers`,
// which must never resurrect an arbitrary child marker.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/subagent.dart';

Map<String, dynamic> _image(int i) => <String, dynamic>{
  'path': 'C:/images/gen_$i.png',
  'mime': 'image/png',
  'width': 1024,
  'height': 1024,
  'mode': i.isEven ? 'text_to_image' : 'image_to_image',
};

void main() {
  test('generated images travel as JSON plus trailing markers', () {
    final outcome = SubagentOutcome(
      summary: 'drew the logo',
      generatedImages: <Map<String, dynamic>>[
        for (var i = 0; i < 3; i++) _image(i),
      ],
    );
    final result = outcome.toToolResultJson();
    final lines = result.split('\n');
    final json = jsonDecode(lines.first) as Map<String, dynamic>;
    expect((json['generated_images'] as List).length, 3);
    expect(
      ((json['generated_images'] as List).first as Map)['mode'],
      'text_to_image',
    );
    expect(lines.length, 4, reason: 'JSON plus one marker per image');
    expect(lines[1], '[image:C:/images/gen_0.png]');
    expect(lines[2], '[image:C:/images/gen_1.png]');
    expect(lines[3], '[image:C:/images/gen_2.png]');
    expect(
      result.length,
      lessThanOrEqualTo(SubagentOutcome.maxEncodedChars),
      reason: 'the JSON body reserves room for the marker lines',
    );
  });

  test('caps generated_images and markers at 4', () {
    final outcome = SubagentOutcome(
      summary: 'many',
      generatedImages: <Map<String, dynamic>>[
        for (var i = 0; i < 6; i++) _image(i),
      ],
    );
    final result = outcome.toToolResultJson();
    final json = jsonDecode(result.split('\n').first) as Map<String, dynamic>;
    expect((json['generated_images'] as List).length, 4);
    expect(result, contains('[image:C:/images/gen_3.png]'));
    expect(result, isNot(contains('gen_4.png')));
  });

  test('a long summary still leaves the marker lines intact', () {
    final outcome = SubagentOutcome(
      summary: 'x' * (SubagentOutcome.maxSummaryChars + 4096),
      generatedImages: <Map<String, dynamic>>[_image(0)],
    );
    final result = outcome.toToolResultJson();
    final lines = result.split('\n');
    expect(lines.last, '[image:C:/images/gen_0.png]');
    expect(result.length, lessThanOrEqualTo(SubagentOutcome.maxEncodedChars));
  });

  test('summary markers stay inert while appended markers survive', () {
    final outcome = SubagentOutcome(
      summary: 'child saw [image:C:/secret.png] and drew something',
      generatedImages: <Map<String, dynamic>>[_image(1)],
    );
    final result = outcome.toToolResultJson();
    final lines = result.split('\n');
    final json = jsonDecode(lines.first) as Map<String, dynamic>;
    final summary = (json['summary'] as String);
    expect(summary, contains('[image-ref: C:/secret.png]'));
    expect(summary, isNot(contains('[image:C:/secret.png]')));
    expect(lines.last, '[image:C:/images/gen_1.png]');
  });

  test('withGeneratedImages copies, and an empty list is a no-op', () {
    const base = SubagentOutcome(summary: 'x');
    expect(identical(base.withGeneratedImages(const []), base), isTrue);
    final withImages = base.withGeneratedImages(<Map<String, dynamic>>[
      _image(0),
    ]);
    expect(withImages.generatedImagePaths, <String>['C:/images/gen_0.png']);
    expect(base.generatedImagePaths, isEmpty);
  });

  test('generatedImagePaths skips blank paths', () {
    final outcome = SubagentOutcome(
      summary: 'x',
      generatedImages: <Map<String, dynamic>>[
        <String, dynamic>{'path': '  '},
        <String, dynamic>{
          'path': 'C:/images/gen_9.png',
          'mode': 'text_to_image',
        },
      ],
    );
    expect(outcome.generatedImagePaths, <String>['C:/images/gen_9.png']);
  });
}
