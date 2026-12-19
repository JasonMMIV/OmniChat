import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';

import '../../../core/models/message_usage.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../theme/app_font_weights.dart';
import '../../../utils/usd_format.dart';

Future<void> showMessageUsageSheet(BuildContext context, MessageUsage usage) {
  final isDesktop =
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.windows ||
      defaultTargetPlatform == TargetPlatform.linux;
  if (isDesktop) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420, maxHeight: 680),
          child: MessageUsageSheet(usage: usage, isDialog: true),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => MessageUsageSheet(usage: usage),
  );
}

class MessageUsageSheet extends StatelessWidget {
  const MessageUsageSheet({
    super.key,
    required this.usage,
    this.isDialog = false,
  });

  final MessageUsage usage;
  final bool isDialog;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final primary = _primaryCost(usage, l10n);
    final kind = usage.costKind;
    final legacyMissing = usage.costUnavailableReason == 'legacyMissingUsage';

    final totalCacheWrite =
        usage.cacheWriteTokens +
        usage.cacheWrite5mTokens +
        usage.cacheWrite1hTokens;
    final totalInput = usage.totalInputTokens;
    final hasCacheBar =
        totalInput > 0 && (usage.cacheReadTokens > 0 || totalCacheWrite > 0);
    final cacheHitPercent = totalInput > 0 && usage.cacheReadTokens > 0
        ? ((usage.cacheReadTokens / totalInput) * 100).round()
        : null;

    final tealAccent = isDark
        ? const Color(0xFF5EEAD4)
        : const Color(0xFF0F766E);
    final amberAccent = isDark
        ? const Color(0xFFFBBF24)
        : const Color(0xFFC26A00);

    final tokenItems = <_TokenItem>[
      if (!legacyMissing || usage.inputTokens > 0)
        _TokenItem(
          label: l10n?.messageUsageInputTokens ?? 'Input',
          value: _formatInt(usage.inputTokens),
          dotColor: hasCacheBar ? cs.primary : null,
        ),
      if (usage.cacheReadTokens > 0)
        _TokenItem(
          label: l10n?.messageUsageCacheReadTokens ?? 'Cache read',
          value: _formatInt(usage.cacheReadTokens),
          dotColor: hasCacheBar ? tealAccent : null,
        ),
      if (usage.cacheWriteTokens > 0)
        _TokenItem(
          label: l10n?.messageUsageCacheWriteTokens ?? 'Cache write',
          value: _formatInt(usage.cacheWriteTokens),
          dotColor: hasCacheBar ? amberAccent : null,
        ),
      if (usage.cacheWrite5mTokens > 0)
        _TokenItem(
          label: l10n?.messageUsageCacheWrite5mTokens ?? 'Cache write 5m',
          value: _formatInt(usage.cacheWrite5mTokens),
          dotColor: hasCacheBar ? amberAccent : null,
        ),
      if (usage.cacheWrite1hTokens > 0)
        _TokenItem(
          label: l10n?.messageUsageCacheWrite1hTokens ?? 'Cache write 1h',
          value: _formatInt(usage.cacheWrite1hTokens),
          dotColor: hasCacheBar ? amberAccent : null,
        ),
      if (!legacyMissing || usage.outputTokens > 0)
        _TokenItem(
          label: l10n?.messageUsageOutputTokens ?? 'Output',
          value: _formatInt(usage.outputTokens),
        ),
      if (usage.reasoningTokens > 0)
        _TokenItem(
          label: l10n?.messageUsageReasoningTokens ?? 'Reasoning',
          value: _formatInt(usage.reasoningTokens),
          indented: true,
        ),
    ];

    final totalTokens = totalInput + usage.outputTokens;
    final showTokenTotal = tokenItems.length >= 2 && totalTokens > 0;

    final billingItems = <_BillingItem>[];
    if (kind != null) {
      final modelId = usage.priceModelId?.trim() ?? '';
      if (modelId.isNotEmpty) {
        billingItems.add(
          _BillingItem(
            label: l10n?.messageUsagePriceModel ?? 'Pricing model',
            value: modelId,
            monospace: true,
          ),
        );
      }
      if (usage.costSource != null) {
        billingItems.add(
          _BillingItem(
            label: l10n?.messageUsagePriceSource ?? 'Price source',
            value: _sourceLabel(l10n, usage.costSource!),
          ),
        );
      }
      if (usage.priceFetchedAt != null &&
          usage.priceFetchedAt!.trim().isNotEmpty) {
        billingItems.add(
          _BillingItem(
            label: l10n?.messageUsagePriceUpdated ?? 'Price data date',
            value: _dateLabel(usage.priceFetchedAt!),
          ),
        );
      }
    } else {
      if (usage.costUsd != null) {
        billingItems.add(
          _BillingItem(
            label: l10n?.messageUsageCost ?? 'Charged',
            value: formatUsd(usage.costUsd) ?? '',
          ),
        );
      }
      if (usage.listCostUsd != null) {
        billingItems.add(
          _BillingItem(
            label: l10n?.messageUsageListCost ?? 'List price',
            value: formatUsd(usage.listCostUsd) ?? '',
          ),
        );
      }
      if (usage.allowanceUsd != null) {
        billingItems.add(
          _BillingItem(
            label: l10n?.messageUsageAllowance ?? 'Go allowance',
            value: formatUsd(usage.allowanceUsd) ?? '',
          ),
        );
      }
      if (usage.billingSource != null) {
        billingItems.add(
          _BillingItem(
            label: l10n?.messageUsageBillingSource ?? 'Billing',
            value: usage.billingSource!,
          ),
        );
      }
    }

    final borderRadius = isDialog
        ? BorderRadius.circular(18)
        : const BorderRadius.vertical(top: Radius.circular(22));

    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: borderRadius,
          border: isDialog
              ? Border.all(
                  color: cs.outlineVariant.withValues(
                    alpha: isDark ? 0.16 : 0.22,
                  ),
                )
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          bottom: !isDialog,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, isDialog ? 16 : 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isDialog) ...[
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: cs.onSurface.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Lucide.Banknote, size: 18, color: cs.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n?.messageUsageTitle ?? 'Usage & cost',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: AppFontWeights.semibold,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Lucide.X,
                        size: 18,
                        color: cs.onSurface.withValues(alpha: 0.65),
                      ),
                      tooltip: MaterialLocalizations.of(context)
                          .closeButtonTooltip,
                    ),
                  ],
                ),
                if (primary != null) ...[
                  const SizedBox(height: 14),
                  _buildHeroCard(context, primary, amberAccent),
                ],
                if (tokenItems.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _SectionTitle(
                          text: l10n?.messageUsageTokens ?? 'Tokens',
                        ),
                      ),
                      if (cacheHitPercent != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            l10n?.messageUsageCacheHitRate(cacheHitPercent) ??
                                'Cache hit $cacheHitPercent%',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: AppFontWeights.semibold,
                              color: tealAccent,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  _GroupedCard(
                    children: [
                      if (hasCacheBar)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                          child: _InputBreakdownBar(
                            uncached: usage.inputTokens,
                            cacheRead: usage.cacheReadTokens,
                            cacheWrite: totalCacheWrite,
                            uncachedColor: cs.primary,
                            cacheReadColor: tealAccent,
                            cacheWriteColor: amberAccent,
                          ),
                        ),
                      for (var i = 0; i < tokenItems.length; i++) ...[
                        if (i > 0) const _CardDivider(),
                        _CardRow(
                          label: tokenItems[i].label,
                          value: tokenItems[i].value,
                          dotColor: tokenItems[i].dotColor,
                          indented: tokenItems[i].indented,
                        ),
                      ],
                      if (showTokenTotal) ...[
                        const _CardDivider(),
                        Container(
                          color: cs.onSurface.withValues(
                            alpha: isDark ? 0.035 : 0.025,
                          ),
                          child: _CardRow(
                            label: l10n?.messageUsageTotalTokens ?? 'Total',
                            value: _formatInt(totalTokens),
                            emphasize: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                if (billingItems.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _SectionTitle(text: l10n?.messageUsageCostSection ?? 'Cost'),
                  _GroupedCard(
                    children: [
                      for (var i = 0; i < billingItems.length; i++) ...[
                        if (i > 0) const _CardDivider(),
                        _CardRow(
                          label: billingItems[i].label,
                          value: billingItems[i].value,
                          monospaceValue: billingItems[i].monospace,
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard(
    BuildContext context,
    _PrimaryCost primary,
    Color amberAccent,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    if (primary.tone == _HeroTone.unknown) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.045)
              : cs.onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: cs.outlineVariant.withValues(alpha: isDark ? 0.14 : 0.18),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(
                Lucide.Info,
                size: 16,
                color: cs.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    primary.pillLabel ?? '',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: AppFontWeights.semibold,
                      color: cs.onSurface,
                    ),
                  ),
                  if (primary.note != null && primary.note!.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      primary.note!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: cs.onSurface.withValues(alpha: 0.64),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    final Color bg;
    final Color border;
    final Color valueColor;
    final Color pillBg;
    final Color pillFg;
    final Color pillBorder;

    switch (primary.tone) {
      case _HeroTone.actual:
        bg = cs.primary.withValues(alpha: isDark ? 0.12 : 0.08);
        border = cs.primary.withValues(alpha: isDark ? 0.30 : 0.24);
        valueColor = cs.primary;
        pillBg = cs.primary.withValues(alpha: isDark ? 0.16 : 0.12);
        pillFg = cs.primary;
        pillBorder = cs.primary.withValues(alpha: 0.28);
        break;
      case _HeroTone.warn:
        bg = amberAccent.withValues(alpha: isDark ? 0.13 : 0.11);
        border = amberAccent.withValues(alpha: 0.28);
        valueColor = amberAccent;
        pillBg = amberAccent.withValues(alpha: isDark ? 0.16 : 0.14);
        pillFg = amberAccent;
        pillBorder = amberAccent.withValues(alpha: 0.30);
        break;
      case _HeroTone.estimate:
      case _HeroTone.neutral:
      case _HeroTone.unknown:
        bg = isDark
            ? Colors.white.withValues(alpha: 0.045)
            : cs.onSurface.withValues(alpha: 0.04);
        border = cs.outlineVariant.withValues(alpha: isDark ? 0.14 : 0.18);
        valueColor = cs.onSurface;
        pillBg = cs.onSurface.withValues(alpha: isDark ? 0.08 : 0.06);
        pillFg = cs.onSurface.withValues(alpha: 0.78);
        pillBorder = cs.outlineVariant.withValues(alpha: 0.2);
        break;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (primary.pillLabel != null && primary.pillLabel!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: pillBorder, width: 0.8),
              ),
              child: Text(
                primary.pillLabel!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: AppFontWeights.semibold,
                  color: pillFg,
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (primary.value.isNotEmpty)
            Text(
              primary.value,
              style: TextStyle(
                fontSize: 26,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          if (primary.note != null && primary.note!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              primary.note!,
              style: TextStyle(
                fontSize: 12.5,
                color: cs.onSurface.withValues(alpha: 0.76),
              ),
            ),
          ],
        ],
      ),
    );
  }

  _PrimaryCost? _primaryCost(MessageUsage usage, AppLocalizations? l10n) {
    final kind = usage.costKind;
    if (kind != null) {
      switch (kind) {
        case 'actual':
          final cost = formatUsd(usage.costUsd);
          if (cost == null) {
            return _PrimaryCost(
              tone: _HeroTone.unknown,
              pillLabel: l10n?.messageUsageUnknown ?? 'Not available',
              value: '',
              note:
                  l10n?.messageUsageUnknownMissingPrice ??
                  'Price data unavailable',
            );
          }
          return _PrimaryCost(
            tone: _HeroTone.actual,
            pillLabel: l10n?.messageUsageCost ?? 'Charged',
            value: cost,
          );
        case 'byokFee':
          final cost = formatUsd(usage.costUsd);
          if (cost == null) {
            return _PrimaryCost(
              tone: _HeroTone.unknown,
              pillLabel: l10n?.messageUsageUnknown ?? 'Not available',
              value: '',
              note:
                  l10n?.messageUsageByokUpstreamNote ??
                  'Upstream model usage is billed separately by your provider.',
            );
          }
          return _PrimaryCost(
            tone: _HeroTone.warn,
            pillLabel: l10n?.messageUsageByokFee ?? 'Service fee',
            value: cost,
            note:
                l10n?.messageUsageByokUpstreamNote ??
                'Upstream model usage is billed separately by your provider.',
          );
        case 'customEstimate':
        case 'providerEstimate':
        case 'referenceEstimate':
          final cost = formatUsd(usage.costUsd);
          if (cost == null) {
            return _PrimaryCost(
              tone: _HeroTone.unknown,
              pillLabel: l10n?.messageUsageUnknown ?? 'Not available',
              value: '',
              note: _reasonLabel(l10n, usage.costUnavailableReason),
            );
          }
          // The `~` prefix already communicates that this amount is an estimate.
          return _PrimaryCost(tone: _HeroTone.estimate, value: '~$cost');
        case 'unknown':
        default:
          return _PrimaryCost(
            tone: _HeroTone.unknown,
            pillLabel: l10n?.messageUsageUnknown ?? 'Not available',
            value: '',
            note: _reasonLabel(l10n, usage.costUnavailableReason),
          );
      }
    }

    final source = (usage.billingSource ?? '').toLowerCase();
    if (source == 'free') {
      return _PrimaryCost(
        tone: _HeroTone.actual,
        pillLabel: l10n?.messageUsageFree ?? 'Free',
        value: r'$0',
      );
    }
    if (source == 'go' || source == 'go-plus') {
      final allowance = usage.allowanceUsd;
      if (allowance != null && allowance > 0) {
        return _PrimaryCost(
          tone: _HeroTone.neutral,
          pillLabel: l10n?.messageUsageAllowance ?? 'Go allowance',
          value: formatUsd(allowance) ?? '',
        );
      }
      final list = formatUsd(usage.listCostUsd ?? usage.costUsd);
      if (list != null) {
        return _PrimaryCost(
          tone: _HeroTone.neutral,
          pillLabel: l10n?.messageUsageListCost ?? 'List price',
          value: list,
        );
      }
      return null;
    }
    final cost = formatUsd(usage.costUsd ?? usage.listCostUsd);
    if (cost == null) return null;
    if (usage.estimated) {
      return _PrimaryCost(tone: _HeroTone.estimate, value: '~$cost');
    }
    return _PrimaryCost(
      tone: _HeroTone.actual,
      pillLabel: l10n?.messageUsageCost ?? 'Charged',
      value: cost,
    );
  }

  static String _sourceLabel(AppLocalizations? l10n, String source) {
    switch (source) {
      case 'openrouterUsage':
      case 'openrouterModels':
        return 'OpenRouter';
      case 'tokenrouterPricing':
        return 'TokenRouter';
      case 'modelsDev':
        return 'models.dev';
      case 'customOverride':
        return l10n?.messageUsageCustomSource ?? 'Custom price';
      case 'opencodeUsage':
        return 'OpenCode';
      case 'mixed':
        return l10n?.messageUsageMixedSource ?? 'Mixed (actual + estimated)';
      default:
        return source;
    }
  }

  static String _reasonLabel(AppLocalizations? l10n, String? reason) {
    switch (reason) {
      case 'missingPrice':
        return l10n?.messageUsageUnknownMissingPrice ??
            'Price data unavailable';
      case 'incompleteUsage':
        return l10n?.messageUsageUnknownIncompleteUsage ??
            'Usage details incomplete';
      case 'unsupportedPricing':
        return l10n?.messageUsageUnknownUnsupportedPricing ??
            'Pricing not supported';
      case 'byokUpstreamSeparate':
        return l10n?.messageUsageByokUpstreamNote ??
            'Upstream model usage is billed separately by your provider.';
      case 'untrustedHost':
        return l10n?.messageUsageUnknownUntrustedHost ??
            'No supported price source for this endpoint';
      case 'oauthSubscription':
        return l10n?.messageUsageUnknownOAuthSubscription ??
            'OAuth subscription endpoints do not use per-token official pricing';
      case 'vertexAI':
        return l10n?.messageUsageUnknownVertexAI ??
            'Vertex AI pricing is not supported for automatic estimates';
      case 'mixedRounds':
        return l10n?.messageUsageUnknownMixedRounds ??
            'Some rounds could not be priced';
      case 'legacyMissingUsage':
        return l10n?.messageUsageUnknownLegacy ??
            'This message has no usage/cost record';
      default:
        return l10n?.messageUsageUnknown ?? 'Not available';
    }
  }

  static String _dateLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length >= 10 && trimmed.contains('T')) {
      return trimmed.substring(0, 10);
    }
    return trimmed;
  }

  static String _formatInt(int value) {
    final sign = value < 0 ? '-' : '';
    final digits = value.abs().toString();
    if (digits.length <= 3) return '$sign$digits';
    final buf = StringBuffer(sign);
    final rem = digits.length % 3;
    if (rem > 0) {
      buf.write(digits.substring(0, rem));
      if (digits.length > rem) buf.write(',');
    }
    for (var i = rem; i < digits.length; i += 3) {
      if (i > rem) buf.write(',');
      buf.write(digits.substring(i, i + 3));
    }
    return buf.toString();
  }
}

enum _HeroTone { actual, estimate, warn, neutral, unknown }

class _PrimaryCost {
  const _PrimaryCost({
    required this.tone,
    required this.value,
    this.pillLabel,
    this.note,
  });

  final _HeroTone tone;
  final String? pillLabel;
  final String value;
  final String? note;
}

class _TokenItem {
  const _TokenItem({
    required this.label,
    required this.value,
    this.dotColor,
    this.indented = false,
  });

  final String label;
  final String value;
  final Color? dotColor;
  final bool indented;
}

class _BillingItem {
  const _BillingItem({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 2, bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: cs.onSurface.withValues(alpha: 0.54),
          fontWeight: AppFontWeights.semibold,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.045)
            : cs.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: cs.outlineVariant.withValues(alpha: isDark ? 0.14 : 0.18),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _CardDivider extends StatelessWidget {
  const _CardDivider();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Divider(
      height: 1,
      thickness: 1,
      color: cs.onSurface.withValues(alpha: 0.07),
    );
  }
}

class _CardRow extends StatelessWidget {
  const _CardRow({
    required this.label,
    required this.value,
    this.dotColor,
    this.indented = false,
    this.emphasize = false,
    this.monospaceValue = false,
  });

  final String label;
  final String value;
  final Color? dotColor;
  final bool indented;
  final bool emphasize;
  final bool monospaceValue;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          if (indented) const SizedBox(width: 12),
          if (dotColor != null) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: emphasize
                    ? AppFontWeights.semibold
                    : FontWeight.w400,
                color: indented
                    ? cs.onSurface.withValues(alpha: 0.56)
                    : cs.onSurface.withValues(alpha: emphasize ? 0.86 : 0.72),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: monospaceValue ? 12.5 : 13,
                fontFamily: monospaceValue ? 'monospace' : null,
                fontWeight: emphasize
                    ? AppFontWeights.semibold
                    : FontWeight.w500,
                color: cs.onSurface,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InputBreakdownBar extends StatelessWidget {
  const _InputBreakdownBar({
    required this.uncached,
    required this.cacheRead,
    required this.cacheWrite,
    required this.uncachedColor,
    required this.cacheReadColor,
    required this.cacheWriteColor,
  });

  final int uncached;
  final int cacheRead;
  final int cacheWrite;
  final Color uncachedColor;
  final Color cacheReadColor;
  final Color cacheWriteColor;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final total = uncached + cacheRead + cacheWrite;
    if (total <= 0) return const SizedBox.shrink();

    final segments = <(int, Color)>[
      if (uncached > 0) (uncached, uncachedColor),
      if (cacheRead > 0) (cacheRead, cacheReadColor),
      if (cacheWrite > 0) (cacheWrite, cacheWriteColor),
    ];
    if (segments.isEmpty) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 6,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(alpha: 0.08),
          ),
          child: Row(
            children: [
              for (var i = 0; i < segments.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  flex: segments[i].$1,
                  child: ColoredBox(color: segments[i].$2),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
