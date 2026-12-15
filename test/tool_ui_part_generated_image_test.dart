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
}
