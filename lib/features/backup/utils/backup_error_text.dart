/// Formats a raw backup error for a snackbar.
///
/// Server responses can be long, multi-line HTML/XML bodies; collapse all
/// whitespace to single spaces and cap the length so the toast stays readable.
String backupErrorDetail(String? raw, {int maxChars = 160}) {
  final collapsed = (raw ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (collapsed.isEmpty || maxChars <= 0) return '';
  final runes = collapsed.runes;
  if (runes.length <= maxChars) return collapsed;
  return '${String.fromCharCodes(runes.take(maxChars - 1))}…';
}
