import 'pricing_types.dart';

/// User-entered per-million-token prices stored at
/// `modelOverrides[logicalKey]['pricing']`.
///
/// A null field means "use the automatic rate"; an explicit zero is a valid
/// custom rate (that bucket is free). Malformed entries are ignored safely.
class ModelPricingOverride {
  const ModelPricingOverride({
    this.input,
    this.output,
    this.cacheRead,
    this.cacheWrite,
  });

  final double? input;
  final double? output;
  final double? cacheRead;
  final double? cacheWrite;

  bool get isEmpty =>
      input == null &&
      output == null &&
      cacheRead == null &&
      cacheWrite == null;

  bool get hasAny => !isEmpty;

  PriceRates get rates => PriceRates(
    input: input,
    output: output,
    cacheRead: cacheRead,
    cacheWrite: cacheWrite,
  );

  static ModelPricingOverride? fromOverrideMap(Map? overrideEntry) {
    if (overrideEntry is! Map) return null;
    final raw = overrideEntry['pricing'];
    if (raw is! Map) return null;
    final parsed = ModelPricingOverride(
      input: parseFiniteNonNegativePrice(raw['input']),
      output: parseFiniteNonNegativePrice(raw['output']),
      cacheRead: parseFiniteNonNegativePrice(
        raw.containsKey('cacheRead') ? raw['cacheRead'] : raw['cache_read'],
      ),
      cacheWrite: parseFiniteNonNegativePrice(
        raw.containsKey('cacheWrite') ? raw['cacheWrite'] : raw['cache_write'],
      ),
    );
    return parsed.isEmpty ? null : parsed;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (input != null) 'input': input,
    if (output != null) 'output': output,
    if (cacheRead != null) 'cacheRead': cacheRead,
    if (cacheWrite != null) 'cacheWrite': cacheWrite,
  };
}
