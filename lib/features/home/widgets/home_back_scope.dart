import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../shared/widgets/interactive_drawer.dart';
import '../utils/home_back_navigation.dart';

/// Two-level Android back navigation for the home chat route.
///
/// Back from an open conversation returns to a fresh new chat in the project
/// the user was viewing; only the new-chat page lets the system back leave the
/// app. The drawer and message-selection mode are dismissed first, like modal
/// surfaces on top of the page. A drawer that is closer to closed counts as
/// closed: an interrupted edge drag leaves it sliding back, and that must not
/// consume the back gesture.
///
/// The root route never pops: every gesture is resolved live and the exit case
/// calls `SystemNavigator.pop()` itself. Resolving live instead of through
/// `PopScope.canPop` keeps the decision correct when state changes without a
/// page rebuild — the drawer animates without rebuilding the page, and voice
/// chat / AI Team append turns outside the composer.
///
/// Only installed on Android (see `HomePage.build`): iOS has no system back
/// button, and the web/dev targets keep the browser's own history behavior.
///
/// Predictive back is not part of this contract: the manifest does not opt
/// into Flutter's `EnableOnBackInvokedCallback`, so the gesture animation is
/// whatever the platform/embedding already provides. Revisit this page if
/// predictive back is enabled later.
class HomeBackScope extends StatelessWidget {
  const HomeBackScope({
    super.key,
    required this.child,
    required this.drawerController,
    required this.isSelecting,
    required this.isNewChatSurface,
    required this.onCancelSelection,
    required this.onOpenNewChat,
  });

  final Widget child;
  final InteractiveDrawerController drawerController;
  final bool Function() isSelecting;
  final bool Function() isNewChatSurface;
  final VoidCallback onCancelSelection;
  final VoidCallback onOpenNewChat;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        final action = resolveHomeBackAction(
          drawerVisible: drawerController.isMostlyOpen,
          selecting: isSelecting(),
          newChatSurface: isNewChatSurface(),
        );
        switch (action) {
          case HomeBackAction.closeDrawer:
            unawaited(drawerController.close());
            break;
          case HomeBackAction.cancelSelection:
            onCancelSelection();
            break;
          case HomeBackAction.openNewChat:
            onOpenNewChat();
            break;
          case HomeBackAction.exitApp:
            // Same platform call the framework would make for a root-route
            // back when nothing intercepts it.
            unawaited(SystemNavigator.pop());
            break;
        }
      },
      child: child,
    );
  }
}
