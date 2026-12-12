import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/shared/widgets/interactive_drawer.dart';

/// A closed drawer must not start a drag inside the edge strip that the Android
/// system back gesture owns. Otherwise an edge back swipe moves the drawer, and
/// the back is swallowed while the drawer slides back.
void main() {
  Widget buildDrawer(
    InteractiveDrawerController controller, {
    DrawerSide side = DrawerSide.left,
  }) {
    return MaterialApp(
      home: InteractiveDrawer(
        controller: controller,
        side: side,
        drawerWidth: 300,
        drawer: const SizedBox(width: 300, child: Text('drawer')),
        child: const Scaffold(body: Center(child: Text('home'))),
      ),
    );
  }

  testWidgets('a left-edge drag does not move the closed drawer', (
    tester,
  ) async {
    final drawer = InteractiveDrawerController();
    await tester.pumpWidget(buildDrawer(drawer));

    final gesture = await tester.startGesture(const Offset(8, 300));
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();

    expect(drawer.value, 0.0);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(drawer.isClosed, isTrue);
  });

  testWidgets('a right-edge drag does not move the closed right drawer', (
    tester,
  ) async {
    final drawer = InteractiveDrawerController();
    await tester.pumpWidget(buildDrawer(drawer, side: DrawerSide.right));

    final gesture = await tester.startGesture(const Offset(792, 300));
    await gesture.moveBy(const Offset(-80, 0));
    await tester.pump();

    expect(drawer.value, 0.0);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(drawer.isClosed, isTrue);
  });

  testWidgets('a drag past the edge strip still opens the drawer', (
    tester,
  ) async {
    final drawer = InteractiveDrawerController();
    await tester.pumpWidget(buildDrawer(drawer));

    final gesture = await tester.startGesture(const Offset(80, 300));
    await gesture.moveBy(const Offset(160, 0));
    await tester.pump();

    expect(drawer.value, greaterThan(0.0));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(drawer.isOpen, isTrue);
  });

  testWidgets('a partly open drawer can be dragged from the edge', (
    tester,
  ) async {
    final drawer = InteractiveDrawerController(initialValue: 0.4);
    await tester.pumpWidget(buildDrawer(drawer));

    final gesture = await tester.startGesture(const Offset(8, 300));
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();

    expect(drawer.value, greaterThan(0.4));

    await gesture.up();
    await tester.pumpAndSettle();
  });
}
