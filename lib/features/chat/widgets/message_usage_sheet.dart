import 'package:flutter/material.dart';

import '../../../core/models/message_usage.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/usd_format.dart';

Future<void> showMessageUsageSheet(BuildContext context, MessageUsage usage) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => MessageUsageSheet(usage: usage),
  );
}

class MessageUsageSheet extends StatelessWidget {
  const MessageUsageSheet({super.key, required this.usage});

  final MessageUsage usage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final primary = _primaryCost(usage, l10n);
    final kind = usage.costKind;
    final legacyMissing = usage.costUnavailableReason == 'legacyMissingUsage';

    final tokenRows = <Widget>[
      if (!legacyMissing || usage.inputTokens > 0)
        _UsageRow(
          label: l10n?.messageUsageInputTokens ?? 'Input',
          value: '${usage.inputTokens}',
        ),
      if (!legacyMissing || usage.outputTokens > 0)
        _UsageRow(
          label: l10n?.messageUsageOutputTokens ?? 'Output',
          value: '${usage.outputTokens}',
        ),
      if (usage.reasoningTokens > 0)
        _UsageRow(
          label: l10n?.messageUsageReasoningTokens ?? 'Reasoning',
          value: '${usage.reasoningTokens}',
        ),
      if (usage.cacheReadTokens > 0)
        _UsageRow(
          label: l10n?.messageUsageCacheReadTokens ?? 'Cache read',
          value: '${usage.cacheReadTokens}',
        ),
      if (usage.cacheWriteTokens > 0)
        _UsageRow(
          label: l10n?.messageUsageCacheWriteTokens ?? 'Cache write',
          value: '${usage.cacheWriteTokens}',
        ),
      if (usage.cacheWrite5mTokens > 0)
        _UsageRow(
          label: l10n?.messageUsageCacheWrite5mTokens ?? 'Cache write 5m',
          value: '${usage.cacheWrite5mTokens}',
        ),
      if (usage.cacheWrite1hTokens > 0)
        _UsageRow(
          label: l10n?.messageUsageCacheWrite1hTokens ?? 'Cache write 1h',
          value: '${usage.cacheWrite1hTokens}',
        ),
    ];

    final isEstimate =
        kind == 'customEstimate' ||
        kind == 'providerEstimate' ||
        kind == 'referenceEstimate' ||
        (kind == null && usage.estimated);

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.onSurface.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.receipt_long_outlined, color: cs.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n?.messageUsageTitle ?? 'Usage & cost',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    tooltip: MaterialLocalizations.of(context)
                        .closeButtonTooltip,
                  ),
                ],
              ),
              if (primary != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cs.primaryContainer.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              primary.label,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: cs.onPrimaryContainer.withOpacity(0.8),
                              ),
                            ),
                            if (primary.note != null &&
                                primary.note!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                primary.note!,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onPrimaryContainer.withOpacity(0.7),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (primary.value.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Text(
                          primary.value,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: cs.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (tokenRows.isNotEmpty) ...[
                const SizedBox(height: 20),
                _SectionTitle(text: l10n?.messageUsageTokens ?? 'Tokens'),
                ...tokenRows,
              ],
              const SizedBox(height: 18),
              _SectionTitle(text: l10n?.messageUsageCostSection ?? 'Cost'),
              if (kind != null) ...[
                if (usage.costSource != null)
                  _UsageRow(
                    label: l10n?.messageUsagePriceSource ?? 'Price source',
                    value: _sourceLabel(l10n, usage.costSource!),
                  ),
                if (usage.priceFetchedAt != null &&
                    usage.priceFetchedAt!.trim().isNotEmpty)
                  _UsageRow(
                    label: l10n?.messageUsagePriceUpdated ?? 'Price data date',
                    value: _dateLabel(usage.priceFetchedAt!),
                  ),
                if (usage.costKind == 'byokFee')
                  _NoteText(
                    text: l10n?.messageUsageByokUpstreamNote ?? 'Upstream model usage is billed separately by your provider.',
                  ),
                if (isEstimate)
                  _NoteText(
                    text: l10n?.messageUsageEstimateDisclaimer ?? 'Token estimate only; platform fees, per-request charges, tools, search and media are excluded.',
                  ),
              ] else ...[
                if (usage.costUsd != null)
                  _UsageRow(
                    label: l10n?.messageUsageCost ?? 'Charged',
                    value: formatUsd(usage.costUsd) ?? '',
                  ),
                if (usage.listCostUsd != null)
                  _UsageRow(
                    label: l10n?.messageUsageListCost ?? 'List price',
                    value: formatUsd(usage.listCostUsd) ?? '',
                  ),
                if (usage.allowanceUsd != null)
                  _UsageRow(
                    label: l10n?.messageUsageAllowance ?? 'Go allowance',
                    value: formatUsd(usage.allowanceUsd) ?? '',
                  ),
                if (usage.billingSource != null)
                  _UsageRow(
                    label: l10n?.messageUsageBillingSource ?? 'Billing',
                    value: usage.billingSource!,
                  ),
                if (usage.estimated)
                  _UsageRow(
                    label: l10n?.messageUsageEstimated ?? 'Estimated',
                    value: '✓',
                  ),
              ],
            ],
          ),
        ),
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
              l10n?.messageUsageUnknown ?? 'Not available',
              '',
              l10n?.messageUsageUnknownMissingPrice ?? 'Price data unavailable',
            );
          }
          return _PrimaryCost(l10n?.messageUsageCost ?? 'Charged', cost);
        case 'byokFee':
          final cost = formatUsd(usage.costUsd);
          if (cost == null) {
            return _PrimaryCost(
              l10n?.messageUsageUnknown ?? 'Not available',
              '',
              l10n?.messageUsageByokUpstreamNote ??
                  'Upstream model usage is billed separately by your provider.',
            );
          }
          return _PrimaryCost(
            l10n?.messageUsageByokFee ?? 'OpenRouter fee (BYOK)',
            cost,
            l10n?.messageUsageByokUpstreamNote ??
                'Upstream model usage is billed separately by your provider.',
          );
        case 'customEstimate':
        case 'providerEstimate':
        case 'referenceEstimate':
          final cost = formatUsd(usage.costUsd);
          if (cost == null) {
            return _PrimaryCost(
              l10n?.messageUsageUnknown ?? 'Not available',
              '',
              _reasonLabel(l10n, usage.costUnavailableReason),
            );
          }
          final mixed = usage.costSource == 'mixed';
          final label = mixed
              ? (l10n?.messageUsageMixedEstimate ?? 'Mixed estimate')
              : kind == 'customEstimate'
              ? (l10n?.messageUsageCustomEstimate ?? 'Custom price estimate')
              : kind == 'providerEstimate'
              ? (l10n?.messageUsageProviderEstimate ??
                    'Provider price estimate')
              : (l10n?.messageUsageReferenceEstimate ??
                    'models.dev reference estimate');
          return _PrimaryCost(label, '≈$cost');
        case 'unknown':
        default:
          return _PrimaryCost(
            l10n?.messageUsageUnknown ?? 'Not available',
            '',
            _reasonLabel(l10n, usage.costUnavailableReason),
          );
      }
    }

    final source = (usage.billingSource ?? '').toLowerCase();
    if (source == 'free') {
      return _PrimaryCost(l10n?.messageUsageFree ?? 'Free', r'$0');
    }
    if (source == 'go' || source == 'go-plus') {
      final allowance = usage.allowanceUsd;
      if (allowance != null && allowance > 0) {
        return _PrimaryCost(
          l10n?.messageUsageAllowance ?? 'Go allowance',
          formatUsd(allowance) ?? '',
        );
      }
      final list = formatUsd(usage.listCostUsd ?? usage.costUsd);
      if (list != null) {
        return _PrimaryCost(l10n?.messageUsageListCost ?? 'List price', list);
      }
      return null;
    }
    final cost = formatUsd(usage.costUsd ?? usage.listCostUsd);
    if (cost == null) return null;
    return _PrimaryCost(
      usage.estimated
          ? (l10n?.messageUsageEstimated ?? 'Estimated')
          : (l10n?.messageUsageCost ?? 'Charged'),
      usage.estimated ? '≈$cost' : cost,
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
}

class _PrimaryCost {
  const _PrimaryCost(this.label, this.value, [this.note]);

  final String label;
  final String value;
  final String? note;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.colorScheme.onSurface.withOpacity(0.58),
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurface.withOpacity(0.72),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteText extends StatelessWidget {
  const _NoteText({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurface.withOpacity(0.6),
        ),
      ),
    );
  }
}
