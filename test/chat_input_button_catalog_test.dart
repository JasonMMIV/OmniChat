import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/features/home/utils/chat_input_button_catalog.dart';

void main() {
  group('chatInputButtonCatalog', () {
    test('ids are unique', () {
      final ids = chatInputButtonCatalog.map((s) => s.id).toSet();
      expect(ids.length, chatInputButtonCatalog.length);
    });

    test('default order covers every catalog button exactly once', () {
      expect(chatInputButtonDefaultOrder.length, chatInputButtonCatalog.length);
      expect(
        chatInputButtonDefaultOrder.toSet(),
        chatInputButtonCatalog.map((s) => s.id).toSet(),
      );
    });

    test('every id resolves via chatInputButtonSpecById', () {
      for (final spec in chatInputButtonCatalog) {
        expect(chatInputButtonSpecById(spec.id), same(spec));
      }
    });

    test('unknown id resolves to null', () {
      expect(chatInputButtonSpecById('does-not-exist'), isNull);
    });

    test('the MCP button became the Add-ons button (2026-11-10)', () {
      expect(chatInputButtonSpecById('addons'), isNotNull);
      expect(chatInputButtonSpecById('mcp'), isNull);
    });

    test('sketch is registered after photos in catalog and default order', () {
      expect(chatInputButtonSpecById('sketch'), isNotNull);
      final catalogIds = chatInputButtonCatalog.map((s) => s.id).toList();
      expect(catalogIds.indexOf('sketch'), catalogIds.indexOf('photos') + 1);
      final orderIds = chatInputButtonDefaultOrder;
      expect(orderIds.indexOf('sketch'), orderIds.indexOf('photos') + 1);
    });
  });

  group('chatInputButtonEffectiveOrder', () {
    test('empty stored order yields the default catalog order', () {
      expect(
        chatInputButtonEffectiveOrder(const []),
        chatInputButtonDefaultOrder,
      );
    });

    test('applies a custom order and keeps the rest appended', () {
      final result = chatInputButtonEffectiveOrder(const [
        'ocr',
        'voice',
        'search',
      ]);
      expect(result.take(3), ['ocr', 'voice', 'search']);
      final rest = chatInputButtonDefaultOrder
          .where((id) => !{'ocr', 'voice', 'search'}.contains(id))
          .toList();
      expect(result.skip(3).toList(), rest);
    });

    test('always returns every catalog id exactly once', () {
      for (final order in [
        const <String>[],
        const ['model', 'model', 'camera'],
        chatInputButtonDefaultOrder.reversed.toList(),
        const ['unknown-1', 'unknown-2'],
      ]) {
        final result = chatInputButtonEffectiveOrder(order);
        expect(result.toSet().length, result.length);
        expect(result.toSet(), chatInputButtonCatalog.map((s) => s.id).toSet());
      }
    });

    test('sketch is appended at the tail for existing custom orders', () {
      final legacyOrder = chatInputButtonDefaultOrder
          .where((id) => id != 'sketch')
          .toList();
      final result = chatInputButtonEffectiveOrder(legacyOrder);
      expect(result.last, 'sketch');
      expect(result.take(legacyOrder.length).toList(), legacyOrder);
    });

    test('sketch can be reordered and hidden via the effective order', () {
      final custom = <String>[
        'sketch',
        ...chatInputButtonDefaultOrder.where((id) => id != 'sketch'),
      ];
      final result = chatInputButtonEffectiveOrder(custom);
      expect(result.first, 'sketch');
      // The input bar drops ids missing from the effective order (hidden).
      expect(result.contains('sketch'), isTrue);
    });

    test('unknown ids in stored order are dropped', () {
      final result = chatInputButtonEffectiveOrder(const [
        'voice',
        'bogus',
        'ocr',
        'bogus2',
      ]);
      expect(result.where((id) => id.startsWith('bogus')), isEmpty);
      expect(result.indexOf('voice'), lessThan(result.indexOf('ocr')));
    });
  });
}
