import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/settings_provider.dart';
import '../../../core/services/agent/subagent_profiles.dart';
import '../../../core/services/file/file_tool_service.dart';
import '../../../core/services/mcp/browser_use_environment.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/subagent_profile_icon.dart';
import '../../../utils/platform_utils.dart';

/// P1-1 (A1): the subagent profile registry editor.
///
/// Reachable from Settings → "Subagent profiles" (immediately before the AI
/// Team entry). A profile decides a helper's tools, permissions and (optionally) a
/// pre-bound provider/model. Built-ins are always present; they may be edited
/// and reset, but their id never changes. Changes apply to the NEXT spawn —
/// a running helper keeps the snapshot it started with.
class SubagentProfilesPage extends StatelessWidget {
  const SubagentProfilesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final settings = context.watch<SettingsProvider>();
    // Desktop-only profiles are hidden on Android/iOS; storage keeps them.
    final profiles = SubagentProfiles.visibleForPlatform(
      settings.subagentProfiles,
    );
    final showBrowserUseCard =
        PlatformUtils.isDesktop &&
        profiles.any((profile) => profile.hasScopedMcp);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.subagentProfilesTitle),
        actions: [
          IconButton(
            tooltip: l10n.subagentProfileNew,
            icon: const Icon(Lucide.Plus, size: 20),
            onPressed: () => _openEditor(context, null),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
              child: Text(
                l10n.subagentProfilesDescription,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: cs.onSurface.withValues(alpha: 0.62),
                ),
              ),
            ),
            _ConcurrencyCard(
              value: settings.subagentMaxConcurrency,
              onChanged: settings.setSubagentMaxConcurrency,
            ),
            if (showBrowserUseCard) ...[
              const SizedBox(height: 12),
              const _BrowserUseEnvironmentCard(),
            ],
            const SizedBox(height: 12),
            for (final profile in profiles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _ProfileRow(
                  profile: profile,
                  onTap: () => _openEditor(context, profile),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditor(
    BuildContext context,
    SubagentProfile? profile,
  ) async {
    final settings = context.read<SettingsProvider>();
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            _SubagentProfileEditorPage(initial: profile, settings: settings),
      ),
    );
  }
}

/// Maximum-parallelism setting (docs/子代理並行實作計畫.md PR 4).
///
/// `1` is the default and keeps the historical fully-serial behaviour. Higher
/// values only ever apply to pure-read helpers; writers, MCP and shell helpers
/// stay serialized per workspace, and a provider that answers 429 degrades back
/// to one helper at a time.
class _ConcurrencyCard extends StatelessWidget {
  const _ConcurrencyCard({required this.value, required this.onChanged});

  final int value;
  final Future<void> Function(int value) onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final selected = value.clamp(1, 3);
    return Material(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Lucide.Network,
                  size: 18,
                  color: cs.onSurface.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.subagentMaxConcurrencyTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final option in const <int>[1, 2, 3])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        option == 1
                            ? l10n.subagentMaxConcurrencySerialOption
                            : '$option',
                      ),
                      selected: selected == option,
                      onSelected: (_) => onChanged(option),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              l10n.subagentMaxConcurrencySubtitle,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: cs.onSurface.withValues(alpha: 0.62),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _SubagentToolAccessMode { all, custom, none }

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({required this.profile, required this.onTap});

  final SubagentProfile profile;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final contextLabel = switch (profile.contextMode) {
      SubagentContextMode.none => null,
      SubagentContextMode.toolResults => l10n.subagentProfileContextToolResults,
      SubagentContextMode.conversationOnly =>
        l10n.subagentProfileContextConversationOnly,
      SubagentContextMode.conversation =>
        l10n.subagentProfileContextConversation,
      SubagentContextMode.full => l10n.subagentProfileContextFull,
    };
    final model = profile.followsConversationModel
        ? l10n.subagentProfileFollowConversation
        : '${profile.providerKey} / ${profile.modelId}';
    final detail = [
      if (profile.readOnly) l10n.subagentProfileReadOnly,
      if (contextLabel != null) contextLabel,
      subagentProfileToolsSummary(l10n, profile),
      model,
    ].join(' · ');

    return Material(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(12, 2, 8, 2),
        leading: SubagentProfileIcon(
          profile: profile,
          size: 20,
          color: cs.primary,
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                profile.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              profile.builtIn
                  ? l10n.subagentProfileBuiltIn
                  : l10n.subagentProfileCustom,
              style: TextStyle(
                fontSize: 10,
                color: cs.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
        subtitle: Text(
          '${profile.id} · $detail',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.35,
            color: cs.onSurface.withValues(alpha: 0.55),
          ),
        ),
        trailing: Icon(
          Lucide.ChevronRight,
          size: 16,
          color: cs.onSurface.withValues(alpha: 0.5),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _SubagentProfileEditorPage extends StatefulWidget {
  const _SubagentProfileEditorPage({
    required this.initial,
    required this.settings,
  });

  final SubagentProfile? initial;
  final SettingsProvider settings;

  @override
  State<_SubagentProfileEditorPage> createState() =>
      _SubagentProfileEditorPageState();
}

class _SubagentProfileEditorPageState
    extends State<_SubagentProfileEditorPage> {
  late final bool _isNew = widget.initial == null;
  late final SubagentProfile _base = widget.initial ?? _newProfile();

  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _instructions;
  late final TextEditingController _maxSteps;
  late final TextEditingController _tokenBudget;
  late final TextEditingController _customTools;
  late final Set<String> _allowedTools;
  late _SubagentToolAccessMode _toolAccessMode = _initialToolAccessMode(
    widget.initial?.allowedTools,
  );
  late bool _readOnly = widget.initial?.readOnly ?? false;
  late bool _imageGeneration =
      (widget.initial?.imageGenerationEnabled ?? false) &&
      _initialToolAccessMode(widget.initial?.allowedTools) !=
          _SubagentToolAccessMode.none;
  late SubagentContextMode _contextMode =
      widget.initial?.contextMode ?? SubagentContextMode.none;
  String? _providerKey;
  String? _modelId;
  String? _error;
  String? _liveError;
  bool _draftTouched = false;

  static _SubagentToolAccessMode _initialToolAccessMode(
    Set<String>? allowedTools,
  ) {
    if (allowedTools == null) return _SubagentToolAccessMode.all;
    if (allowedTools.isEmpty) return _SubagentToolAccessMode.none;
    return _SubagentToolAccessMode.custom;
  }

  static SubagentProfile _newProfile() =>
      const SubagentProfile(id: '', name: '', description: '');

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _base.name);
    _description = TextEditingController(text: _base.description);
    _instructions = TextEditingController(text: _base.instructions);
    _maxSteps = TextEditingController(text: _base.maxSteps?.toString() ?? '');
    _tokenBudget = TextEditingController(
      text: _base.tokenBudget?.toString() ?? '',
    );
    final selectable = _selectableTools.toSet();
    final initialAllowed = _base.allowedTools ?? const <String>{};
    _allowedTools = initialAllowed.where(selectable.contains).toSet();
    _customTools = TextEditingController(
      text: initialAllowed
          // Image tools are managed by the dedicated Image generation switch;
          // listing them in the free-text field would be confusing.
          .where(
            (name) =>
                !selectable.contains(name) &&
                !subagentImageToolNames.contains(name),
          )
          .join(', '),
    );
    _providerKey = _base.providerKey;
    _modelId = _base.modelId;
    for (final controller in <TextEditingController>[
      _name,
      _description,
      _instructions,
      _maxSteps,
      _tokenBudget,
      _customTools,
    ]) {
      controller.addListener(_onDraftChanged);
    }
  }

  @override
  void dispose() {
    _name.removeListener(_onDraftChanged);
    _description.removeListener(_onDraftChanged);
    _instructions.removeListener(_onDraftChanged);
    _maxSteps.removeListener(_onDraftChanged);
    _tokenBudget.removeListener(_onDraftChanged);
    _customTools.removeListener(_onDraftChanged);
    _name.dispose();
    _description.dispose();
    _instructions.dispose();
    _maxSteps.dispose();
    _tokenBudget.dispose();
    _customTools.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    // Only providers the user has enabled are selectable. Disabled configs
    // stay in storage (and can be re-enabled) but must not be offered here:
    // a helper bound to one could never run.
    final providers = <String, ProviderConfig>{
      for (final entry in widget.settings.providerConfigs.entries)
        if (entry.value.enabled) entry.key: entry.value,
    };
    final providerIds = providers.keys.toList()..sort();
    // A profile can outlive the provider it was bound to (deleted/disabled
    // config or a backup restored on another device). Treat it as "follow
    // conversation" for display so the dropdown never asserts; the save path
    // reports the problem instead of persisting a dangling id.
    final selectedProvider =
        (_providerKey != null && providers.containsKey(_providerKey))
        ? _providerKey
        : null;
    // P1-1: only models the user actually added and left enabled. A stale
    // model id is not inserted back into the list; save-time validation asks
    // the user to pick a currently enabled model.
    final models = <String>[
      if (selectedProvider != null)
        ...providers[selectedProvider]!.enabledModels,
    ]..sort();
    final selectedModel = (_modelId != null && models.contains(_modelId))
        ? _modelId
        : null;
    final bindingWarning = _bindingWarning(l10n);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _isNew ? l10n.subagentProfileNew : l10n.subagentProfileEdit,
        ),
        actions: [
          TextButton(onPressed: _save, child: Text(l10n.subagentProfileSave)),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if ((_liveError ?? _error) != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  (_liveError ?? _error)!,
                  style: TextStyle(fontSize: 12, color: cs.error),
                ),
              )
            else if (bindingWarning != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  bindingWarning,
                  style: TextStyle(fontSize: 12, color: cs.error),
                ),
              ),
            _field(l10n.subagentProfileName, _name),
            _field(
              l10n.subagentProfileDescriptionLabel,
              _description,
              maxLines: 2,
            ),
            _field(
              l10n.subagentProfileInstructions,
              _instructions,
              maxLines: 6,
              hint: l10n.subagentProfileInstructionsHint,
            ),
            if (_base.hasScopedMcp)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: cs.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Lucide.Globe, size: 16, color: cs.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.browserUseScopedToolsBadge,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: cs.onSurface.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.subagentProfileReadOnly,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                l10n.subagentProfileReadOnlySubtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurface.withValues(alpha: 0.55),
                ),
              ),
              value: _readOnly,
              onChanged: (v) => setState(() {
                _readOnly = v;
                if (v) {
                  _allowedTools.removeWhere(subagentWriteToolNames.contains);
                  _imageGeneration = false;
                }
              }),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                l10n.subagentProfileImageGeneration,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.subagentProfileImageGenerationSubtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  if (!_readOnly &&
                      _toolAccessMode != _SubagentToolAccessMode.none &&
                      widget.settings.imageModelKey == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        l10n.subagentProfileImageGenerationNoModel,
                        style: TextStyle(fontSize: 11.5, color: cs.error),
                      ),
                    ),
                ],
              ),
              // Write tool: a read-only profile can never produce a file, and a
              // no-tools profile has nothing to call it with.
              value:
                  _imageGeneration &&
                  !_readOnly &&
                  _toolAccessMode != _SubagentToolAccessMode.none,
              onChanged:
                  _readOnly || _toolAccessMode == _SubagentToolAccessMode.none
                  ? null
                  : (v) => setState(() => _imageGeneration = v),
            ),
            const Divider(height: 20),
            _sectionLabel(context, l10n.subagentProfileContextMode),
            _contextModePicker(context, l10n),
            const Divider(height: 20),
            _sectionLabel(context, l10n.subagentProfileModel),
            _modelPicker(
              context,
              l10n,
              providerIds,
              models,
              selectedProvider,
              selectedModel,
            ),
            const Divider(height: 20),
            _sectionLabel(context, l10n.subagentProfileAllowedTools),
            _toolAccessPicker(context, l10n),
            if (_toolAccessMode == _SubagentToolAccessMode.custom) ...[
              if (_effectiveCustomTools().isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(2, 6, 2, 2),
                  child: Text(
                    l10n.subagentProfileToolsCustomEmptyWarning,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.35,
                      color: cs.error,
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              for (final name in _selectableTools) _toolCheckbox(name, l10n),
              _field(
                l10n.subagentProfileCustomTools,
                _customTools,
                maxLines: 2,
                hint: l10n.subagentProfileCustomToolsHint,
              ),
            ],
            const Divider(height: 20),
            _sectionLabel(context, l10n.subagentProfileMaxSteps),
            _field(
              l10n.subagentProfileMaxSteps,
              _maxSteps,
              keyboardType: TextInputType.number,
              hint: l10n.subagentProfileMaxStepsHint,
            ),
            _field(
              l10n.subagentProfileTokenBudget,
              _tokenBudget,
              keyboardType: TextInputType.number,
              hint: l10n.subagentProfileTokenBudgetHint,
            ),
            const SizedBox(height: 12),
            if (!_isNew && !_base.builtIn)
              OutlinedButton.icon(
                onPressed: _delete,
                icon: Icon(Lucide.Trash2, size: 16, color: cs.error),
                label: Text(
                  l10n.subagentProfileDelete,
                  style: TextStyle(color: cs.error),
                ),
              ),
            if (!_isNew)
              TextButton.icon(
                onPressed: _duplicate,
                icon: const Icon(Lucide.CopyPlus, size: 16),
                label: Text(l10n.subagentProfileDuplicate),
              ),
            if (_base.builtIn)
              TextButton.icon(
                onPressed: _resetBuiltIn,
                icon: const Icon(Lucide.RotateCcw, size: 16),
                label: Text(l10n.subagentProfileReset),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: cs.onSurface.withValues(alpha: 0.5),
        ),
      ),
    );
  }

  /// Shared decoration so labels, hints and floating labels match the 13.5px
  /// input text instead of Material's larger default label style.
  InputDecoration _inputDecoration(String label, {String? hint}) {
    final cs = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(
        fontSize: 13.5,
        color: cs.onSurface.withValues(alpha: 0.6),
      ),
      floatingLabelStyle: TextStyle(
        fontSize: 11.5,
        color: cs.onSurface.withValues(alpha: 0.55),
      ),
      hintStyle: TextStyle(
        fontSize: 13.5,
        color: cs.onSurface.withValues(alpha: 0.45),
      ),
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    String? hint,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        style: const TextStyle(fontSize: 13.5),
        decoration: _inputDecoration(label, hint: hint),
      ),
    );
  }

  Widget _toolCheckbox(String name, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final blocked = _readOnly && subagentWriteToolNames.contains(name);
    return CheckboxListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(name, style: const TextStyle(fontSize: 13)),
      subtitle: blocked
          ? Text(
              l10n.subagentProfileWriteBlocked,
              style: TextStyle(
                fontSize: 11,
                color: cs.onSurface.withValues(alpha: 0.55),
              ),
            )
          : null,
      value: _allowedTools.contains(name),
      onChanged: blocked
          ? null
          : (v) => setState(() {
              if (v == true) {
                _allowedTools.add(name);
              } else {
                _allowedTools.remove(name);
              }
            }),
    );
  }

  Set<String> _parsedCustomTools() {
    final result = <String>{};
    for (final raw in _customTools.text.split(RegExp(r'[\s,]+'))) {
      final name = raw.trim();
      if (name.isNotEmpty) result.add(name);
    }
    return result;
  }

  Set<String> _effectiveCustomTools() =>
      <String>{..._allowedTools, ..._parsedCustomTools()}
          .where((name) => !_readOnly || !subagentWriteToolNames.contains(name))
          .toSet();

  SubagentProfile _buildProfile({required String id, required bool builtIn}) {
    return SubagentProfile(
      id: id,
      name: _name.text.trim(),
      description: _description.text.trim(),
      instructions: _instructions.text.trim(),
      allowedTools: () {
        final base = switch (_toolAccessMode) {
          _SubagentToolAccessMode.all => null,
          _SubagentToolAccessMode.none => const <String>{},
          _SubagentToolAccessMode.custom => _effectiveCustomTools(),
        };
        if (base == null) return null;
        final next = Set<String>.of(base);
        // The switch owns the image entry so a stale custom-tools entry cannot
        // keep it listed after the user turns it off.
        if (_imageGeneration &&
            !_readOnly &&
            _toolAccessMode != _SubagentToolAccessMode.none) {
          next.add('generate_image');
        } else {
          next.remove('generate_image');
        }
        return next;
      }(),
      readOnly: _readOnly,
      imageGenerationEnabled: _imageGeneration && !_readOnly,
      contextMode: _contextMode,
      providerKey: _providerKey,
      modelId: _providerKey == null ? null : _modelId,
      maxSteps: int.tryParse(_maxSteps.text.trim()),
      tokenBudget: int.tryParse(_tokenBudget.text.trim()),
      builtIn: builtIn,
      // Scoped wiring is not user-editable but must survive a save (and a
      // duplicate), or editing `browser_use` would silently disable its
      // on-demand Chrome DevTools tools until the next built-in merge.
      scopedMcpPresetId: _base.scopedMcpPresetId,
      scopedToolPrefixes: _base.scopedToolPrefixes,
      desktopOnly: _base.desktopOnly,
    );
  }

  Widget _toolAccessPicker(BuildContext context, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    // A scoped profile (`browser_use`) with `allowedTools: {}` is NOT a pure
    // reasoning helper: it still owns the on-demand Chrome DevTools tools. The
    // generic "No tools" copy would contradict the badge above.
    final scopedOnly = _base.hasScopedMcp;
    final hint = switch (_toolAccessMode) {
      _SubagentToolAccessMode.all => l10n.subagentProfileToolsAllHint,
      _SubagentToolAccessMode.custom => l10n.subagentProfileToolsCustomHint,
      _SubagentToolAccessMode.none =>
        scopedOnly
            ? l10n.subagentProfileToolsScopedOnlyHint
            : l10n.subagentProfileToolsNoneHint,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<_SubagentToolAccessMode>(
          key: const ValueKey('subagent-profile-tool-access-field'),
          initialValue: _toolAccessMode,
          isExpanded: true,
          decoration: _inputDecoration(l10n.subagentProfileAllowedTools),
          items: [
            DropdownMenuItem<_SubagentToolAccessMode>(
              value: _SubagentToolAccessMode.all,
              child: Text(
                l10n.subagentProfileToolsAll,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem<_SubagentToolAccessMode>(
              value: _SubagentToolAccessMode.custom,
              child: Text(
                l10n.subagentProfileToolsCustom,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem<_SubagentToolAccessMode>(
              value: _SubagentToolAccessMode.none,
              child: Text(
                scopedOnly
                    ? l10n.subagentProfileToolsScopedOnly
                    : l10n.subagentProfileToolsNone,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _draftTouched = true;
              _toolAccessMode = value;
              _liveError = _computeLiveError();
            });
          },
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            hint,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: cs.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ),
      ],
    );
  }

  Widget _contextModePicker(BuildContext context, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final hint = switch (_contextMode) {
      SubagentContextMode.none => l10n.subagentProfileContextNoneHint,
      SubagentContextMode.toolResults =>
        l10n.subagentProfileContextToolResultsHint,
      SubagentContextMode.conversationOnly =>
        l10n.subagentProfileContextConversationOnlyHint,
      SubagentContextMode.conversation =>
        l10n.subagentProfileContextConversationHint,
      SubagentContextMode.full => l10n.subagentProfileContextFullHint,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<SubagentContextMode>(
          key: const ValueKey('subagent-profile-context-mode-field'),
          initialValue: _contextMode,
          isExpanded: true,
          decoration: _inputDecoration(l10n.subagentProfileContextMode),
          items: [
            DropdownMenuItem<SubagentContextMode>(
              value: SubagentContextMode.none,
              child: Text(
                l10n.subagentProfileContextNone,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem<SubagentContextMode>(
              value: SubagentContextMode.toolResults,
              child: Text(
                l10n.subagentProfileContextToolResults,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem<SubagentContextMode>(
              value: SubagentContextMode.conversationOnly,
              child: Text(
                l10n.subagentProfileContextConversationOnly,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem<SubagentContextMode>(
              value: SubagentContextMode.conversation,
              child: Text(
                l10n.subagentProfileContextConversation,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            DropdownMenuItem<SubagentContextMode>(
              value: SubagentContextMode.full,
              child: Text(
                l10n.subagentProfileContextFull,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _draftTouched = true;
              _contextMode = value;
              _liveError = _computeLiveError();
            });
          },
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            hint,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.35,
              color: cs.onSurface.withValues(alpha: 0.55),
            ),
          ),
        ),
      ],
    );
  }

  Widget _modelPicker(
    BuildContext context,
    AppLocalizations l10n,
    List<String> providerIds,
    List<String> models,
    String? selectedProvider,
    String? selectedModel,
  ) {
    return Column(
      children: [
        DropdownButtonFormField<String?>(
          value: selectedProvider,
          isExpanded: true,
          decoration: _inputDecoration(l10n.subagentProfileProvider),
          items: [
            DropdownMenuItem<String?>(
              value: null,
              child: Text(
                l10n.subagentProfileFollowConversation,
                style: const TextStyle(fontSize: 13),
              ),
            ),
            for (final id in providerIds)
              DropdownMenuItem<String?>(
                value: id,
                child: Text(
                  widget.settings.providerConfigs[id]?.name ?? id,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
          ],
          onChanged: (value) => setState(() {
            _draftTouched = true;
            _providerKey = value;
            _modelId = null;
            _liveError = _computeLiveError();
          }),
        ),
        const SizedBox(height: 10),
        if (selectedProvider != null && models.isNotEmpty)
          DropdownButtonFormField<String>(
            value: selectedModel,
            isExpanded: true,
            decoration: _inputDecoration(l10n.subagentProfileModel),
            items: [
              for (final id in models)
                DropdownMenuItem<String>(
                  value: id,
                  child: Text(
                    id,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
            ],
            onChanged: (value) => setState(() {
              _draftTouched = true;
              _modelId = value;
              _liveError = _computeLiveError();
            }),
          ),
      ],
    );
  }

  List<String> get _selectableTools {
    final names = <String>{
      for (final def in FileToolService.getToolDefinitions())
        ((def['function'] as Map)['name'] ?? '').toString(),
      'get_console_errors',
      'web_fetch',
      'search_web',
      'shell_run',
      'shell_exec',
    }..removeWhere((n) => n.isEmpty);
    final sorted = names.toList()..sort();
    return sorted;
  }

  /// P1-1: validate while the user edits instead of only on Save. The error
  /// text is rendered above the form, mirroring the save-time messages so the
  /// user sees the same wording in both paths.
  void _onDraftChanged() {
    if (!mounted) return;
    setState(() {
      _draftTouched = true;
      // A draft change invalidates the previous save/delete error. Without
      // this reset, fixing the field would fall back to the stale banner.
      _error = null;
      _liveError = _computeLiveError();
    });
  }

  String? _computeLiveError() {
    if (!_draftTouched) return null;
    final l10n = AppLocalizations.of(context)!;
    final name = _name.text.trim();
    if (name.isEmpty) return l10n.subagentProfileNameRequired;
    final id = _isNew ? _slug(name) : _base.id;
    if (_isNew) {
      if (!SubagentProfiles.isValidId(id)) {
        return l10n.subagentProfileIdInvalid;
      }
      if (widget.settings.subagentProfiles.any((p) => p.id == id)) {
        return l10n.subagentProfileIdInUse;
      }
      if (widget.settings.subagentProfiles.length >=
          SubagentProfiles.maxProfiles) {
        return l10n.subagentProfileLimitReached;
      }
    }
    if (_maxSteps.text.trim().isNotEmpty &&
        int.tryParse(_maxSteps.text.trim()) == null) {
      return l10n.subagentProfileMaxStepsRange;
    }
    if (_tokenBudget.text.trim().isNotEmpty &&
        int.tryParse(_tokenBudget.text.trim()) == null) {
      return l10n.subagentProfileTokenBudgetRange;
    }
    final pairError = _providerModelError(l10n);
    if (pairError != null) return pairError;
    final error = SubagentProfiles.validate(
      _buildProfile(id: id, builtIn: SubagentProfiles.builtInIds.contains(id)),
      isNew: _isNew,
    );
    return error == null ? null : _errorText(l10n, error);
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    _draftTouched = true;
    final live = _computeLiveError();
    if (live != null) {
      setState(() {
        _error = null;
        _liveError = live;
      });
      return;
    }
    final id = _isNew ? _slug(_name.text) : _base.id;
    if (_isNew && !SubagentProfiles.isValidId(id)) {
      setState(() => _error = l10n.subagentProfileIdInvalid);
      return;
    }
    final pairError = _providerModelError(l10n);
    if (pairError != null) {
      setState(() => _error = pairError);
      return;
    }
    final profile = _buildProfile(
      id: id,
      builtIn: SubagentProfiles.builtInIds.contains(id),
    );
    final error = SubagentProfiles.validate(profile, isNew: _isNew);
    if (error != null) {
      setState(() => _error = _errorText(l10n, error));
      return;
    }
    final current = widget.settings.subagentProfiles;
    final existingIds = current.map((p) => p.id).toSet();
    if (_isNew && existingIds.contains(id)) {
      setState(() => _error = l10n.subagentProfileIdInUse);
      return;
    }
    if (_isNew && current.length >= SubagentProfiles.maxProfiles) {
      setState(() => _error = l10n.subagentProfileLimitReached);
      return;
    }
    final next = <SubagentProfile>[
      for (final p in current)
        if (p.id == id) profile else p,
      if (!existingIds.contains(id)) profile,
    ];
    await widget.settings.setSubagentProfiles(next);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  /// Immediate warning for a saved binding that is no longer usable. Unlike
  /// [_providerModelError], this avoids nagging before the user has picked a
  /// model; the model picker already shows the no-enabled-models state.
  String? _bindingWarning(AppLocalizations l10n) {
    final key = _providerKey;
    if (key == null) return null;
    final cfg = widget.settings.providerConfigs[key];
    if (cfg == null || !cfg.enabled) {
      return l10n.subagentProfileProviderMissing;
    }
    final model = (_modelId ?? '').trim();
    if (model.isNotEmpty) {
      return cfg.isModelEnabled(model)
          ? null
          : l10n.subagentProfileModelUnavailable;
    }
    if (cfg.enabledModels.isEmpty) {
      return l10n.subagentProfileNoEnabledModels;
    }
    return null;
  }

  /// Validates the provider/model pair against the *active* registry. A
  /// disabled provider/model is not usable by a runtime helper even though it
  /// still exists in storage, so the editor treats it as unavailable.
  String? _providerModelError(AppLocalizations l10n) {
    final key = _providerKey;
    if (key == null) return null;
    final cfg = widget.settings.providerConfigs[key];
    if (cfg == null || !cfg.enabled) {
      return l10n.subagentProfileProviderMissing;
    }
    final model = (_modelId ?? '').trim();
    if (model.isNotEmpty) {
      if (!cfg.isModelEnabled(model)) {
        return l10n.subagentProfileModelUnavailable;
      }
      return null;
    }
    if (cfg.enabledModels.isEmpty) {
      return l10n.subagentProfileNoEnabledModels;
    }
    return l10n.subagentProfileModelPair;
  }

  String _errorText(AppLocalizations l10n, String code) {
    switch (code) {
      case 'invalid_id':
        return l10n.subagentProfileIdInvalid;
      case 'built_in_id':
        return l10n.subagentProfileIdReserved;
      case 'name_required':
        return l10n.subagentProfileNameRequired;
      case 'name_too_long':
      case 'description_too_long':
      case 'instructions_too_long':
        return l10n.subagentProfileValueTooLong;
      case 'model_pair_required':
        return l10n.subagentProfileModelPair;
      case 'max_steps_out_of_range':
        return l10n.subagentProfileMaxStepsRange;
      case 'token_budget_out_of_range':
        return l10n.subagentProfileTokenBudgetRange;
      default:
        return l10n.subagentProfileNameRequired;
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.subagentProfileDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.subagentProfileCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.subagentProfileDelete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final next = widget.settings.subagentProfiles
        .where((p) => p.id != _base.id)
        .toList();
    await widget.settings.setSubagentProfiles(next);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _duplicate() async {
    final l10n = AppLocalizations.of(context)!;
    final current = widget.settings.subagentProfiles;
    if (current.length >= SubagentProfiles.maxProfiles) {
      setState(() => _error = l10n.subagentProfileLimitReached);
      return;
    }
    final ids = current.map((p) => p.id).toSet();
    final stem = _base.id.length > 28 ? _base.id.substring(0, 28) : _base.id;
    var index = 2;
    var id = '${stem}_copy';
    while (ids.contains(id) || !SubagentProfiles.isValidId(id)) {
      id = '${stem}_copy$index';
      index++;
    }
    final baseName = _name.text.trim().isEmpty ? _base.name : _name.text.trim();
    final copy = _buildProfile(
      id: id,
      builtIn: false,
    ).copyWith(name: '$baseName copy');
    final error = SubagentProfiles.validate(copy, isNew: false);
    if (error != null) {
      setState(() => _error = _errorText(l10n, error));
      return;
    }
    if (copy.providerKey != null) {
      final cfg = widget.settings.providerConfigs[copy.providerKey];
      if (cfg == null || !cfg.enabled) {
        setState(() => _error = l10n.subagentProfileProviderMissing);
        return;
      }
      if (copy.modelId == null || !cfg.isModelEnabled(copy.modelId!)) {
        setState(() => _error = l10n.subagentProfileModelUnavailable);
        return;
      }
    }
    await widget.settings.setSubagentProfiles(<SubagentProfile>[
      ...current,
      copy,
    ]);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  Future<void> _resetBuiltIn() async {
    final current = widget.settings.subagentProfiles;
    final defaults = SubagentProfiles.builtIn(_base.id);
    await widget.settings.setSubagentProfiles(<SubagentProfile>[
      for (final p in current)
        if (p.id == _base.id) defaults else p,
    ]);
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  /// Slug from the display name; the id is immutable once created.
  String _slug(String name) {
    final lower = name.toLowerCase().trim();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      final ok =
          (ch.codeUnitAt(0) >= 97 && ch.codeUnitAt(0) <= 122) ||
          (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57);
      if (ok) {
        buffer.write(ch);
      } else if (buffer.isNotEmpty && !buffer.toString().endsWith('_')) {
        buffer.write('_');
      }
    }
    var id = buffer.toString().replaceAll(RegExp(r'_+$'), '');
    if (id.isEmpty) return '';
    if (!RegExp(r'^[a-z]').hasMatch(id)) id = 'a$id';
    return id.length > 40 ? id.substring(0, 40) : id;
  }
}

/// Phase 2: desktop readiness + custom browser path for `browser_use`.
///
/// The probe is fully async, so the card renders immediately with a
/// placeholder and updates when `npx`/Chrome detection finishes. A custom
/// path is stored device-locally (`browser_use_executable_path_v1`).
class _BrowserUseEnvironmentCard extends StatefulWidget {
  const _BrowserUseEnvironmentCard();

  @override
  State<_BrowserUseEnvironmentCard> createState() =>
      _BrowserUseEnvironmentCardState();
}

class _BrowserUseEnvironmentCardState
    extends State<_BrowserUseEnvironmentCard> {
  late final TextEditingController _pathController;
  Future<BrowserUseReadiness>? _future;

  @override
  void initState() {
    super.initState();
    _pathController = TextEditingController();
  }

  /// Test doubles implement the provider via `noSuchMethod`; never let the
  /// card crash a settings-page test because one newer getter is absent.
  String _customPath(SettingsProvider settings) {
    try {
      return settings.browserUseExecutablePath;
    } catch (_) {
      return '';
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final settings = context.read<SettingsProvider>();
    if (_future == null) {
      final path = _customPath(settings);
      _pathController.text = path;
      _future = BrowserUseEnvironment.check(
        customBrowserPath: path,
        forceRefresh: true,
      );
    }
  }

  @override
  void dispose() {
    _pathController.dispose();
    super.dispose();
  }

  void _recheck() {
    final settings = context.read<SettingsProvider>();
    setState(() {
      _future = BrowserUseEnvironment.check(
        customBrowserPath: _customPath(settings),
        forceRefresh: true,
      );
    });
  }

  Future<void> _savePath(String value) async {
    final settings = context.read<SettingsProvider>();
    await settings.setBrowserUseExecutablePath(value.trim());
    if (!mounted) return;
    _recheck();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Lucide.Globe,
                  size: 18,
                  color: cs.onSurface.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.browserUseEnvironmentTitle,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.browserUseRecheck,
                  visualDensity: VisualDensity.compact,
                  onPressed: _recheck,
                  icon: const Icon(Lucide.RefreshCw, size: 16),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FutureBuilder<BrowserUseReadiness>(
              future: _future,
              builder: (context, snapshot) {
                final readiness = snapshot.data;
                final String text;
                final Color color;
                if (readiness == null) {
                  text = l10n.browserUseStatusChecking;
                  color = cs.onSurface.withValues(alpha: 0.6);
                } else if (readiness.isReady) {
                  text =
                      '${l10n.browserUseStatusReady} — ${readiness.browser?.label ?? ''}';
                  color = Colors.green.shade600;
                } else {
                  text = switch (readiness.status) {
                    BrowserUseReadinessStatus.unsupportedPlatform =>
                      l10n.browserUseStatusUnsupported,
                    BrowserUseReadinessStatus.missingBrowser =>
                      l10n.browserUseStatusMissingBrowser,
                    BrowserUseReadinessStatus.missingNode =>
                      l10n.browserUseStatusMissingNode,
                    BrowserUseReadinessStatus.missingBoth =>
                      l10n.browserUseStatusMissingBoth,
                    BrowserUseReadinessStatus.ready =>
                      l10n.browserUseStatusReady,
                  };
                  color = cs.error;
                }
                return Text(
                  text,
                  style: TextStyle(fontSize: 12, height: 1.35, color: color),
                );
              },
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('browser-use-executable-path-field'),
              controller: _pathController,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: l10n.browserUseExecutablePathLabel,
                hintText: l10n.browserUseExecutablePathHint,
                labelStyle: TextStyle(
                  fontSize: 13,
                  color: cs.onSurface.withValues(alpha: 0.6),
                ),
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: cs.onSurface.withValues(alpha: 0.45),
                ),
                isDense: true,
                suffixIcon: IconButton(
                  icon: const Icon(Lucide.Check, size: 16),
                  tooltip: l10n.subagentProfileSave,
                  onPressed: () => _savePath(_pathController.text),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onSubmitted: _savePath,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.browserUseIsolatedNote,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: cs.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
