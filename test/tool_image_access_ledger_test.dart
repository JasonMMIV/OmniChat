// ToolImageAccessLedger: the exact-path trust list shared by both image
// directions (tool result → model vision, and model → image-to-image source).
// Windows normalization and the 256-entry eviction are the parts that break
// other features silently when wrong.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/file/tool_image_access_ledger.dart';

void main() {
  setUp(ToolImageAccessLedger.clear);
  tearDown(ToolImageAccessLedger.clear);

  test('allow() is visible to contains() and snapshot()', () {
    ToolImageAccessLedger.allow('/tmp/images/gen_1.png');
    expect(ToolImageAccessLedger.contains('/tmp/images/gen_1.png'), isTrue);
    expect(ToolImageAccessLedger.snapshot(), contains('/tmp/images/gen_1.png'));
  });

  test('normalizes separators and Windows case', () {
    final path = Platform.isWindows
        ? r'C:\Users\me\Pictures\Cat.PNG'
        : '/tmp/images/Cat.PNG';
    ToolImageAccessLedger.allow(path);
    if (Platform.isWindows) {
      expect(
        ToolImageAccessLedger.contains('c:/users/me/pictures/cat.png'),
        isTrue,
      );
      expect(
        ToolImageAccessLedger.contains(r'C:/USERS/ME/pictures/cat.png'),
        isTrue,
      );
    } else {
      expect(ToolImageAccessLedger.contains('/tmp/images/Cat.PNG'), isTrue);
      expect(ToolImageAccessLedger.contains('/tmp/images/cat.png'), isFalse);
    }
  });

  test('blank paths are ignored', () {
    ToolImageAccessLedger.allow('   ');
    expect(ToolImageAccessLedger.snapshot(), isEmpty);
  });

  test('caps the ledger at 256 entries, evicting the oldest', () {
    for (var i = 0; i < 300; i++) {
      ToolImageAccessLedger.allow('/tmp/images/gen_$i.png');
    }
    final snapshot = ToolImageAccessLedger.snapshot();
    expect(snapshot.length, ToolImageAccessLedger.maxEntries);
    expect(snapshot.contains('/tmp/images/gen_0.png'), isFalse);
    expect(snapshot.contains('/tmp/images/gen_299.png'), isTrue);
  });

  test('re-allowing a path keeps it recent', () {
    for (var i = 0; i < 256; i++) {
      ToolImageAccessLedger.allow('/tmp/images/gen_$i.png');
    }
    // Touch the oldest entry, then overflow by one: gen_1 (not gen_0) should
    // be evicted after the touched entry moved to the newest position.
    ToolImageAccessLedger.allow('/tmp/images/gen_0.png');
    ToolImageAccessLedger.allow('/tmp/images/gen_300.png');
    final snapshot = ToolImageAccessLedger.snapshot();
    expect(snapshot.contains('/tmp/images/gen_0.png'), isTrue);
    expect(snapshot.contains('/tmp/images/gen_1.png'), isFalse);
  });

  test('clear() empties the ledger', () {
    ToolImageAccessLedger.allow('/tmp/images/gen_1.png');
    ToolImageAccessLedger.clear();
    expect(ToolImageAccessLedger.snapshot(), isEmpty);
    expect(ToolImageAccessLedger.contains('/tmp/images/gen_1.png'), isFalse);
  });
}
