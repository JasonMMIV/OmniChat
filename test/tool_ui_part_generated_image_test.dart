// ToolUIPart's helper-image extras must survive copyWith and the lazy detail
// merge; otherwise a rebuilt card silently loses the spawn/delegate thumbnail
// and the "+N" badge.

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/features/chat/widgets/chat_message_widget.dart';

void main() {
  test('copyWith preserves the generated-image extras', () {
    const part = ToolUIPart(
      id: 'p1',
      toolName: 'spawn_subagent',
      arguments: <String, dynamic>{},
      generatedImagePath: 'C:/images/gen_1.png',
      generatedImageCount: 3,
    );

    final copied = part.copyWith(loading: true);
    expect(copied.generatedImagePath, 'C:/images/gen_1.png');
    expect(copied.generatedImageCount, 3);
  });

  test('withLoadedDetail maps the persisted extras', () {
    const part = ToolUIPart(
      id: 'p1',
      toolName: 'spawn_subagent',
      arguments: <String, dynamic>{},
    );

    final loaded = part.withLoadedDetail(<String, dynamic>{
      'content': '{"generated_images": []}',
      'generatedImagePath': 'C:/images/gen_2.png',
      'generatedImageCount': '2',
    });
    expect(loaded.generatedImagePath, 'C:/images/gen_2.png');
    expect(loaded.generatedImageCount, 2);
    expect(loaded.contentLoaded, isTrue);
  });

  test('a detail without the extras keeps the current values', () {
    const part = ToolUIPart(
      id: 'p1',
      toolName: 'spawn_subagent',
      arguments: <String, dynamic>{},
      generatedImagePath: 'C:/images/gen_3.png',
      generatedImageCount: 4,
    );

    final loaded = part.withLoadedDetail(<String, dynamic>{'content': '{}'});
    expect(loaded.generatedImagePath, 'C:/images/gen_3.png');
    expect(loaded.generatedImageCount, 4);
  });

  test('collects completed generate_image paths in call order, once', () {
    const parts = <ToolUIPart>[
      ToolUIPart(
        id: 'a',
        toolName: 'generate_image',
        arguments: <String, dynamic>{},
        imagePath: 'C:/images/a.png',
      ),
      ToolUIPart(
        id: 'b',
        toolName: 'generate_image',
        arguments: <String, dynamic>{},
        loading: true,
        imagePath: 'C:/images/b.png',
      ),
      ToolUIPart(
        id: 'c',
        toolName: 'file_view_image',
        arguments: <String, dynamic>{},
        imagePath: 'C:/images/c.png',
      ),
      ToolUIPart(
        id: 'd',
        toolName: 'generate_image',
        arguments: <String, dynamic>{},
        imagePath: 'C:/images/a.png',
      ),
      ToolUIPart(
        id: 'e',
        toolName: 'generate_image',
        arguments: <String, dynamic>{},
        imagePath: 'C:/images/e.png',
      ),
    ];

    expect(generatedImagePathsForTest(parts), <String>[
      'C:/images/a.png',
      'C:/images/e.png',
    ]);
    expect(generatedImagePathsForTest(null), isEmpty);
  });

  test('falls back to the [image:...] marker, not helper extras', () {
    const extraWins = ToolUIPart(
      id: 'f',
      toolName: 'generate_image',
      arguments: <String, dynamic>{},
      imagePath: 'C:/images/extra.png',
      content: '{"type":"image_generation","status":"ok"}\n[image:C:/images/marker.png]',
    );
    const fallback = ToolUIPart(
      id: 'g',
      toolName: 'generate_image',
      arguments: <String, dynamic>{},
      content: '{"type":"image_generation","status":"ok"}\n[image:C:/images/fallback.png]',
    );
    const helper = ToolUIPart(
      id: 's',
      toolName: 'spawn_subagent',
      arguments: <String, dynamic>{},
      generatedImagePath: 'C:/images/helper.png',
      generatedImageCount: 2,
    );

    expect(generatedImagePathsForTest(<ToolUIPart>[extraWins]), <String>[
      'C:/images/extra.png',
    ]);
    expect(generatedImagePathsForTest(<ToolUIPart>[fallback]), <String>[
      'C:/images/fallback.png',
    ]);
    expect(generatedImagePathsForTest(<ToolUIPart>[helper]), isEmpty);
  });
}
