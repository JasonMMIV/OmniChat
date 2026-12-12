import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/features/home/widgets/home_back_scope.dart';
import 'package:OmniChat/shared/widgets/interactive_drawer.dart';

/// End-to-end wiring of the two-level Android back gesture: every gesture is
/// resolved live (so drawer animations and message changes never go stale) and
/// only the new-chat page is allowed to call `SystemNavigator.pop()`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<MethodCall> platformCalls;

  setUp(() {
    platformCalls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  bool didRequestExit() =>
      platformCalls.any((call) => call.method == 'SystemNavigator.pop');

  Widget buildHome({
    required InteractiveDrawerController drawerController,
    required bool Function() isSelecting,
    required bool Function() isNewChatSurface,
    required VoidCallback onCancelSelection,
    required VoidCallback onOpenNewChat,
  }) {
    return MaterialApp(
      home: HomeBackScope(
        drawerController: drawerController,
        isSelecting: isSelecting,
        isNewChatSurface: isNewChatSurface,
        onCancelSelection: onCancelSelection,
        onOpenNewChat: onOpenNewChat,
        child: InteractiveDrawer(
          controller: drawerController,
          drawerWidth: 200,
          drawer: const SizedBox(
            width: 200,
            height: 400,
            child: Text('drawer'),
          ),
          child: const Scaffold(body: Center(child: Text('home'))),
        ),
      ),
    );
  }

  testWidgets('new-chat page: back leaves the app', (tester) async {
    final drawer = InteractiveDrawerController();
    var newChats = 0;
    var cancels = 0;

    await tester.pumpWidget(
      buildHome(
        drawerController: drawer,
        isSelecting: () => false,
        isNewChatSurface: () => true,
        onCancelSelection: () => cancels++,
        onOpenNewChat: () => newChats++,
      ),
    );

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(newChats, 0);
    expect(cancels, 0);
    expect(didRequestExit(), isTrue);
  });

  testWidgets('conversation: back opens a new chat instead of leaving', (
    tester,
  ) async {
    final drawer = InteractiveDrawerController();
    var newChats = 0;

    await tester.pumpWidget(
      buildHome(
        drawerController: drawer,
        isSelecting: () => false,
        isNewChatSurface: () => false,
        onCancelSelection: () {},
        onOpenNewChat: () => newChats++,
      ),
    );

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(newChats, 1);
    expect(didRequestExit(), isFalse);
  });

  testWidgets('open drawer: back closes it before touching the page', (
    tester,
  ) async {
    final drawer = InteractiveDrawerController(initialValue: 1.0);
    var newChats = 0;
    var cancels = 0;

    await tester.pumpWidget(
      buildHome(
        drawerController: drawer,
        isSelecting: () => false,
        isNewChatSurface: () => false,
        onCancelSelection: () => cancels++,
        onOpenNewChat: () => newChats++,
      ),
    );
    expect(drawer.isOpen, isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(drawer.isClosed, isTrue);
    expect(newChats, 0);
    expect(cancels, 0);
    expect(didRequestExit(), isFalse);
  });

  testWidgets('selection mode: back cancels selection first', (tester) async {
    final drawer = InteractiveDrawerController();
    var newChats = 0;
    var cancels = 0;

    await tester.pumpWidget(
      buildHome(
        drawerController: drawer,
        isSelecting: () => true,
        isNewChatSurface: () => false,
        onCancelSelection: () => cancels++,
        onOpenNewChat: () => newChats++,
      ),
    );

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(cancels, 1);
    expect(newChats, 0);
    expect(didRequestExit(), isFalse);
  });

  testWidgets('a drawer below the midpoint does not take the back', (
    tester,
  ) async {
    // An interrupted left-edge drag leaves the drawer sliding back from a small
    // progress. That back must leave the app, not close the drawer.
    final drawer = InteractiveDrawerController(initialValue: 0.2);
    await tester.pumpWidget(
      buildHome(
        drawerController: drawer,
        isSelecting: () => false,
        isNewChatSurface: () => true,
        onCancelSelection: () {},
        onOpenNewChat: () {},
      ),
    );

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(didRequestExit(), isTrue);
  });

  testWidgets('a drawer past the midpoint takes the back', (tester) async {
    final drawer = InteractiveDrawerController(initialValue: 0.6);
    await tester.pumpWidget(
      buildHome(
        drawerController: drawer,
        isSelecting: () => false,
        isNewChatSurface: () => true,
        onCancelSelection: () {},
        onOpenNewChat: () {},
      ),
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(drawer.isClosed, isTrue);
    expect(didRequestExit(), isFalse);
  });

  testWidgets('state is read live, without needing a page rebuild', (
    tester,
  ) async {
    final drawer = InteractiveDrawerController(initialValue: 1.0);
    var newChats = 0;

    // State changes underneath the open drawer without rebuilding the scope:
    // the same gesture must still close the drawer, and the next one must exit
    // the app instead of opening another new chat.
    var newChatSurface = false;
    await tester.pumpWidget(
      buildHome(
        drawerController: drawer,
        isSelecting: () => false,
        isNewChatSurface: () => newChatSurface,
        onCancelSelection: () {},
        onOpenNewChat: () => newChats++,
      ),
    );

    newChatSurface = true;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(drawer.isClosed, isTrue);
    expect(newChats, 0);
    expect(didRequestExit(), isFalse);

    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(newChats, 0);
    expect(didRequestExit(), isTrue);
  });
}
