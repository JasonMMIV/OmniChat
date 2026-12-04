/// One citation row resolved from a message's search results, keyed by the
/// number the model wrote in its `[citation](index:id)` marker.
typedef CitationSource = ({String label, String title, String url});

final RegExp _citationMarker = RegExp(
  r'\[\s*citation\s*\]\(([^)]*)\)',
  caseSensitive: false,
);

final RegExp _fenceLine = RegExp(r'^ {0,3}(```|~~~)');

/// Whether [text] contains at least one `[citation](index:id)` marker.
bool hasCitationMarkers(String text) {
  // Cheap guard before the regex; exports run this once per message.
  if (!text.toLowerCase().contains('citation')) return false;
  return _citationMarker.hasMatch(text);
}

/// Rewrites every `[citation](index:id)` marker in [text] for plain-text
/// exports.
///
/// The chat renderer turns each marker into a tappable numbered pill backed by
/// the message's `search_web` / `builtin_search` tool results. An exported
/// Markdown/TXT file has no renderer, so the marker has to be materialized into
/// a real link (or a bare `[n]` when the row cannot be found) instead of
/// shipping a dead `index:id` link.
///
/// [markdown] selects the inline form (`[1](<url>)`) versus the TXT form
/// (`[1]`). Fenced code blocks and inline code spans are left untouched so a
/// model that quotes the syntax is not rewritten.
///
/// Resolution mirrors the in-app tap handler: citation `id` first, then a
/// numeric `index`, then an id that already looks like a URL.
({String text, List<CitationSource> sources}) resolveCitationMarkers(
  String text,
  List<Map<String, dynamic>> citations, {
  bool markdown = true,
}) {
  if (text.isEmpty || !hasCitationMarkers(text)) {
    return (text: text, sources: const <CitationSource>[]);
  }

  final byId = <String, Map<String, dynamic>>{};
  final byIndex = <String, Map<String, dynamic>>{};
  for (final citation in citations) {
    final id = (citation['id'] ?? '').toString().trim();
    if (id.isNotEmpty) byId.putIfAbsent(id, () => citation);
    final index = (citation['index'] ?? '').toString().trim();
    if (index.isNotEmpty) byIndex.putIfAbsent(index, () => citation);
  }

  final sources = <String, CitationSource>{};

  String? replacementFor(String payload) {
    final separator = payload.indexOf(':');
    if (separator <= 0 || separator == payload.length - 1) return null;
    // The in-app renderer only understands exactly one colon (`index:id`).
    if (payload.indexOf(':', separator + 1) != -1) return null;
    final label = payload.substring(0, separator).trim();
    final id = payload.substring(separator + 1).trim();
    if (label.isEmpty || id.isEmpty) return null;

    var citation = byId[id];
    var url = (citation?['url'] ?? '').toString().trim();
    if (url.isEmpty) {
      final index = int.tryParse(id);
      if (index != null) {
        citation = byIndex[index.toString()];
        url = (citation?['url'] ?? '').toString().trim();
      }
    }
    if (url.isEmpty && (id.contains('/') || id.contains('.'))) {
      url = id;
    }
    if (url.isNotEmpty) {
      final title = (citation?['title'] ?? '')
          .toString()
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      sources.putIfAbsent(label, () => (label: label, title: title, url: url));
    }
    if (!markdown || url.isEmpty) return '[$label]';
    return '[$label](<${_escapeLinkDestination(url)}>)';
  }

  final out = StringBuffer();
  var inFence = false;
  final lines = text.split('\n');
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_fenceLine.hasMatch(line)) {
      inFence = !inFence;
      out.write(line);
    } else if (inFence) {
      out.write(line);
    } else {
      out.write(_rewriteLine(line, replacementFor));
    }
    if (i < lines.length - 1) out.write('\n');
  }

  return (text: out.toString(), sources: sources.values.toList());
}

/// Escapes the few characters that would break a Markdown link label.
String _escapeLinkText(String value) =>
    value.replaceAll('[', r'\[').replaceAll(']', r'\]');

/// Percent-encodes the characters that are illegal inside a `<...>` Markdown
/// link destination. Existing percent escapes are left untouched.
String _escapeLinkDestination(String url) =>
    url.replaceAll('<', '%3C').replaceAll('>', '%3E').replaceAll(' ', '%20');

String _rewriteLine(String line, String? Function(String) replacementFor) {
  final matches = _citationMarker.allMatches(line).toList();
  if (matches.isEmpty) return line;
  final out = StringBuffer();
  var cursor = 0;
  for (final match in matches) {
    // An odd number of backticks before the marker means it sits inside an
    // inline code span.
    final backticks = '`'.allMatches(line.substring(0, match.start)).length;
    if (backticks.isOdd) continue;
    final replacement = replacementFor(match.group(1) ?? '');
    if (replacement == null) continue;
    out.write(line.substring(cursor, match.start));
    out.write(replacement);
    cursor = match.end;
  }
  if (cursor == 0) return line;
  out.write(line.substring(cursor));
  return out.toString();
}

/// Renders the per-message source list appended after the exported content.
///
/// [header] is already localized (the export reuses the existing
/// `chatMessageWidgetCitationsTitle(count)` string). Returns an empty string
/// when nothing was resolved.
String formatCitationReferences(
  List<CitationSource> sources, {
  required String header,
  bool markdown = true,
}) {
  if (sources.isEmpty) return '';
  final out = StringBuffer();
  out.writeln(markdown ? '**$header**' : header);
  out.writeln('');
  for (final source in sources) {
    if (!markdown) {
      out.writeln(
        source.title.isEmpty
            ? '[${source.label}] ${source.url}'
            : '[${source.label}] ${source.title} - ${source.url}',
      );
      continue;
    }
    final title = source.title.isEmpty ? source.url : source.title;
    out.writeln(
      '[${source.label}] [${_escapeLinkText(title)}]'
      '(<${_escapeLinkDestination(source.url)}>)',
    );
  }
  return out.toString().trimRight();
}
