import 'package:flutter/material.dart';

import '../../core/services/agent/subagent_profiles.dart';
import '../../icons/lucide_adapter.dart';
import '../../l10n/app_localizations.dart';

/// Compact localized summary of a profile's tool-access configuration
/// ("All tools" / "No tools" / "{count} tools"), shared by Settings and the
/// Add-ons subagent picker so the two lists can never drift.
String subagentProfileToolsSummary(
  AppLocalizations l10n,
  SubagentProfile profile,
) {
  final allowed = profile.allowedTools;
  // A scoped profile owns an on-demand MCP preset (`chrome_devtools__*`).
  // Showing "No tools" for `browser_use` would be actively misleading — the
  // parent model decides whether to delegate from this summary.
  if (profile.hasScopedMcp) {
    final scoped = l10n.subagentProfileToolsScopedMcp;
    if (allowed == null) {
      return '$scoped · ${l10n.subagentProfileToolsAll}';
    }
    if (allowed.isEmpty) return scoped;
    return '$scoped + ${allowed.length}';
  }
  if (allowed == null) return l10n.subagentProfileToolsAll;
  if (allowed.isEmpty) return l10n.subagentProfileToolsNoneShort;
  return l10n.subagentProfileToolsCount('${allowed.length}');
}

/// Role icon for a subagent profile.
///
/// The umbrella subagent identity is `UserRoundGroup`; each built-in role
/// keeps a distinct glyph so the Add-ons menu and the settings list stay
/// recognizable at a glance. Custom profiles use `ContactRound`.
IconData subagentProfileIcon(String id) {
  switch (id) {
    case 'general':
      return Lucide.UserRoundCheck;
    case 'explore':
      return Lucide.Compass;
    case 'reviewer':
      return Lucide.Eye;
    case 'researcher':
      return Lucide.UserRoundSearch;
    case 'coder':
      return Lucide.Code;
    case 'browser_use':
      return Lucide.Globe;
    default:
      return Lucide.ContactRound;
  }
}

/// [subagentProfileIcon] as a widget.
///
/// Read-only profiles use the same role icon as writable ones; read-only
/// state is conveyed by the subtitle text, not by a lock badge.
class SubagentProfileIcon extends StatelessWidget {
  const SubagentProfileIcon({
    super.key,
    required this.profile,
    this.size = 16,
    this.color,
  });

  final SubagentProfile profile;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Icon(subagentProfileIcon(profile.id), size: size, color: color);
  }
}
