/// Formats a USD amount for the small message stats line and usage sheet.
///
/// The precision ladder keeps cent-scale charges readable while still
/// preserving the tiny per-request Go allowance values (for example
/// `$0.00000695`).
String? formatUsd(double? value) {
  if (value == null || value.isNaN || value.isInfinite) return null;
  if (value == 0) return r'$0';
  final magnitude = value.abs();
  final decimals = magnitude >= 0.01
      ? 4
      : magnitude >= 0.0001
      ? 6
      : 8;
  var text = value.toStringAsFixed(decimals);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
  }
  return '\$$text';
}

/// Formats a USD/1M-token price with fixed decimal notation.
///
/// Never uses scientific notation (e.g. `0.00005`, not `5e-5`). Returns an
/// empty string for null/invalid values so hints can fall back to l10n copy.
String formatPricePerMtok(double? value) {
  if (value == null || !value.isFinite || value < 0) return '';
  if (value == 0) return '0';
  var text = '';
  for (var decimals = 2; decimals <= 12; decimals++) {
    final candidate = value.toStringAsFixed(decimals);
    final parsed = double.tryParse(candidate);
    if (parsed == null) continue;
    final tolerance = value < 1 ? 1e-12 : value.abs() * 1e-12;
    if ((parsed - value).abs() <= tolerance) {
      text = candidate;
      break;
    }
  }
  if (text.isEmpty) text = value.toStringAsFixed(12);
  if (text.contains('.')) {
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
  }
  return text.isEmpty ? '0' : text;
}
