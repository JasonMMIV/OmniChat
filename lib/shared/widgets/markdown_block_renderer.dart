// ignore_for_file: deprecated_member_use

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:gpt_markdown/custom_widgets/unordered_ordered_list.dart';
import 'package:gpt_markdown/gpt_markdown.dart';

/// Placeholder span emitted by block components when
/// [GptMarkdownConfig.blocksRenderDirectly] is enabled, carrying [bare] so
/// [buildMarkdownBlockColumn] can unpack the block directly into a [Column]
/// instead of nesting it inside a parent [RenderParagraph].
///
/// If these spans ever fall back into a standalone [RichText] outside
/// [buildMarkdownBlockColumn], it renders gracefully as a normal [WidgetSpan]
/// showing [bare], simply losing direct cross-block selection.
class DirectBlockWidgetSpan extends WidgetSpan {
  const DirectBlockWidgetSpan({
    required this.bare,
    super.alignment = PlaceholderAlignment.baseline,
    super.baseline = TextBaseline.alphabetic,
    super.style,
  }) : super(child: bare);

  final Widget bare;
}

/// Mixin for [BlockMd] subclasses so they emit [DirectBlockWidgetSpan] when
/// [GptMarkdownConfig.blocksRenderDirectly] is active, avoiding `WidgetSpan`
/// nesting and double text scaling.
mixin DirectBlockSpanMixin on BlockMd {
  @override
  InlineSpan span(BuildContext context, String text, GptMarkdownConfig config) {
    if (!config.blocksRenderDirectly) {
      return super.span(context, text, config);
    }
    // Mirrors package:gpt_markdown 1.3.0 BlockMd.span indent probing (cap 4).
    final matches = RegExp(r'^(?<spaces>\ \ +).*').firstMatch(text);
    final spaces = matches?.namedGroup('spaces');
    final indentLength = math.min(spaces?.length ?? 0, 4);
    Widget child = build(context, text, config);
    if (indentLength > 0) {
      child = UnorderedListView(
        spacing: indentLength * 1.0,
        textDirection: config.textDirection,
        scalesItsOwnText: true,
        child: child,
      );
    }
    return DirectBlockWidgetSpan(bare: child);
  }
}

/// Renders [source] as block-segmented [Column] children (when multiple blocks
/// or paragraphs exist) or a single widget, eliminating legacy root-paragraph
/// [WidgetSpan] bounding-box inversions that break single-drag text selection.
Widget buildMarkdownBlockColumn(
  BuildContext context,
  String source,
  GptMarkdownConfig config, {
  bool includeGlobal = true,
  double? blockSpacing,
}) {
  final spans = MarkdownComponent.generate(
    context,
    source,
    config,
    includeGlobal,
  );
  return _buildWidgetFromTopLevelSpans(
    context,
    spans,
    config,
    blockSpacing: blockSpacing,
  );
}

Widget _buildWidgetFromTopLevelSpans(
  BuildContext context,
  List<InlineSpan> spans,
  GptMarkdownConfig config, {
  double? blockSpacing,
}) {
  if (spans.isEmpty) {
    return const SizedBox.shrink();
  }

  final gap = blockSpacing ?? _defaultBlockGap(context, config);
  final widgets = <Widget>[];
  final run = <InlineSpan>[];
  bool sawBlockOrBlankBeforeRun = false;
  bool pendingBlankGap = false;

  void addGapIfNeeded() {
    if (!pendingBlankGap || widgets.isEmpty) {
      pendingBlankGap = false;
      return;
    }
    widgets.add(SizedBox(height: gap));
    pendingBlankGap = false;
  }

  void flushRun({required bool followedByBlockOrBlank}) {
    if (run.isEmpty) return;
    final trimmed = _trimEdgeNewlines(
      run,
      trimLeading: sawBlockOrBlankBeforeRun,
      trimTrailing: followedByBlockOrBlank,
    );
    run.clear();
    if (trimmed.isEmpty) return;

    addGapIfNeeded();
    widgets.add(
      config.getRich(
        TextSpan(style: config.style, children: trimmed),
        ambientScaling: config.blocksRenderDirectly,
      ),
    );
  }

  for (final span in spans) {
    if (span is DirectBlockWidgetSpan) {
      flushRun(followedByBlockOrBlank: true);
      addGapIfNeeded();
      widgets.add(span.bare);
      sawBlockOrBlankBeforeRun = true;
      continue;
    }

    if (_isBlankBreakSpan(span)) {
      flushRun(followedByBlockOrBlank: true);
      if (widgets.isNotEmpty) {
        pendingBlankGap = true;
      }
      sawBlockOrBlankBeforeRun = true;
      continue;
    }

    // Also split prose runs if a literal text leaf contains `\n\n+` (e.g.
    // when inline-only generation is used in a container without `NewLines`).
    if (_splitLiteralParagraphBreaks(
      span,
      onRunSpan: run.add,
      onBlankBreak: () {
        flushRun(followedByBlockOrBlank: true);
        if (widgets.isNotEmpty) {
          pendingBlankGap = true;
        }
        sawBlockOrBlankBeforeRun = true;
      },
    )) {
      continue;
    }

    run.add(span);
  }

  flushRun(followedByBlockOrBlank: false);

  if (widgets.isEmpty) {
    return const SizedBox.shrink();
  }
  if (widgets.length == 1) {
    return widgets.first;
  }
  return MarkdownBlockSelectionScope(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    ),
  );
}

double _defaultBlockGap(BuildContext context, GptMarkdownConfig config) {
  final fontSize = config.style?.fontSize ?? 15.5;
  final scaled = MediaQuery.textScalerOf(context).scale(fontSize);
  return scaled * 0.55;
}

bool _isBlankBreakSpan(InlineSpan span) {
  if (span is! TextSpan) return false;
  if (span.children != null && span.children!.isNotEmpty) return false;
  final text = span.text;
  if (text == null || text.isEmpty) return false;
  return _blankBreakExactRe.hasMatch(text);
}

final RegExp _blankBreakExactRe = RegExp(r'^[ \t]*\n(?:[ \t]*\n)+[ \t]*$');
final RegExp _blankBreakSplitRe = RegExp(r'\n(?:[ \t]*\n)+');

bool _splitLiteralParagraphBreaks(
  InlineSpan span, {
  required void Function(InlineSpan) onRunSpan,
  required VoidCallback onBlankBreak,
}) {
  if (span is! TextSpan) return false;
  if (span.children != null && span.children!.isNotEmpty) return false;
  final text = span.text;
  if (text == null || !text.contains('\n\n')) return false;

  final matches = _blankBreakSplitRe.allMatches(text).toList(growable: false);
  if (matches.isEmpty) return false;

  var cursor = 0;
  for (final match in matches) {
    if (match.start > cursor) {
      onRunSpan(
        TextSpan(
          text: text.substring(cursor, match.start),
          style: span.style,
          recognizer: span.recognizer,
          mouseCursor: span.mouseCursor,
          onEnter: span.onEnter,
          onExit: span.onExit,
          semanticsLabel: span.semanticsLabel,
          locale: span.locale,
          spellOut: span.spellOut,
        ),
      );
    }
    onBlankBreak();
    cursor = match.end;
  }
  if (cursor < text.length) {
    onRunSpan(
      TextSpan(
        text: text.substring(cursor),
        style: span.style,
        recognizer: span.recognizer,
        mouseCursor: span.mouseCursor,
        onEnter: span.onEnter,
        onExit: span.onExit,
        semanticsLabel: span.semanticsLabel,
        locale: span.locale,
        spellOut: span.spellOut,
      ),
    );
  }
  return true;
}

List<InlineSpan> _trimEdgeNewlines(
  List<InlineSpan> spans, {
  required bool trimLeading,
  required bool trimTrailing,
}) {
  final list = List<InlineSpan>.of(spans);

  if (trimLeading) {
    while (list.isNotEmpty) {
      final first = list.first;
      if (first is TextSpan &&
          (first.children == null || first.children!.isEmpty) &&
          first.recognizer == null) {
        final text = first.text ?? '';
        if (text == '\n' || text.trim().isEmpty && text.contains('\n')) {
          list.removeAt(0);
          continue;
        }
        if (text.startsWith('\n')) {
          final stripped = text.substring(1);
          if (stripped.isEmpty) {
            list.removeAt(0);
          } else {
            list[0] = TextSpan(
              text: stripped,
              style: first.style,
              mouseCursor: first.mouseCursor,
              onEnter: first.onEnter,
              onExit: first.onExit,
              semanticsLabel: first.semanticsLabel,
              locale: first.locale,
              spellOut: first.spellOut,
            );
          }
        }
      }
      break;
    }
  }

  if (trimTrailing) {
    while (list.isNotEmpty) {
      final last = list.last;
      if (last is TextSpan &&
          (last.children == null || last.children!.isEmpty) &&
          last.recognizer == null) {
        final text = last.text ?? '';
        if (text == '\n' || text.trim().isEmpty && text.contains('\n')) {
          list.removeLast();
          continue;
        }
        if (text.endsWith('\n')) {
          final stripped = text.substring(0, text.length - 1);
          if (stripped.isEmpty) {
            list.removeLast();
          } else {
            list[list.length - 1] = TextSpan(
              text: stripped,
              style: last.style,
              mouseCursor: last.mouseCursor,
              onEnter: last.onEnter,
              onExit: last.onExit,
              semanticsLabel: last.semanticsLabel,
              locale: last.locale,
              spellOut: last.spellOut,
            );
          }
        }
      }
      break;
    }
  }

  return list;
}

/// Groups multiple block/paragraph children inside a [SelectionContainer] whose
/// delegate inserts `'\n'` between stacked blocks (and `' '` between
/// horizontally aligned fragments such as list markers and text).
class MarkdownBlockSelectionScope extends StatefulWidget {
  const MarkdownBlockSelectionScope({super.key, required this.child});

  final Widget child;

  @override
  State<MarkdownBlockSelectionScope> createState() =>
      _MarkdownBlockSelectionScopeState();
}

class _MarkdownBlockSelectionScopeState
    extends State<MarkdownBlockSelectionScope> {
  late final _BlockSeparatorSelectionDelegate _delegate =
      _BlockSeparatorSelectionDelegate();

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (SelectionContainer.maybeOf(context) == null) {
      return widget.child;
    }
    return SelectionContainer(delegate: _delegate, child: widget.child);
  }
}

class _BlockSeparatorSelectionDelegate
    extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    return _joinSelectedContent(
      selectables: selectables,
      sameRowSeparator: ' ',
      nextRowSeparator: '\n',
      avoidDoubleSpaceOnSameRow: true,
    );
  }
}

/// Groups table cells inside a [SelectionContainer] whose delegate joins cells
/// on the same row with `'\t'` and separate rows with `'\n'`.
class TableSelectionScope extends StatefulWidget {
  const TableSelectionScope({super.key, required this.child});

  final Widget child;

  @override
  State<TableSelectionScope> createState() => _TableSelectionScopeState();
}

class _TableSelectionScopeState extends State<TableSelectionScope> {
  late final _TableSelectionDelegate _delegate = _TableSelectionDelegate();

  @override
  void dispose() {
    _delegate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (SelectionContainer.maybeOf(context) == null) {
      return widget.child;
    }
    return SelectionContainer(delegate: _delegate, child: widget.child);
  }
}

class _TableSelectionDelegate extends StaticSelectionContainerDelegate {
  @override
  SelectedContent? getSelectedContent() {
    return _joinSelectedContent(
      selectables: selectables,
      sameRowSeparator: '\t',
      nextRowSeparator: '\n',
      avoidDoubleSpaceOnSameRow: false,
    );
  }
}

// If a selectable's screen rect is unavailable (e.g. detached render box or
// non-invertible transform), separator detection safely degrades to
// nextRowSeparator ('\n'). Assumes StaticSelectionContainerDelegate registration
// order matches visual reading order (true for Column and Table).
SelectedContent? _joinSelectedContent({
  required List<Selectable> selectables,
  required String sameRowSeparator,
  required String nextRowSeparator,
  required bool avoidDoubleSpaceOnSameRow,
}) {
  final selected = <({Selectable selectable, String text})>[];
  for (final selectable in selectables) {
    final content = selectable.getSelectedContent();
    if (content == null || content.plainText.isEmpty) continue;
    selected.add((selectable: selectable, text: content.plainText));
  }
  if (selected.isEmpty) return null;

  final buffer = StringBuffer();
  Rect? prevRect;
  String? prevText;

  for (final entry in selected) {
    final currRect = _selectableScreenRect(entry.selectable);
    if (buffer.isNotEmpty) {
      final sameRow =
          prevRect != null &&
          currRect != null &&
          currRect.top < prevRect.bottom - 2.0 &&
          prevRect.top < currRect.bottom - 2.0;
      if (sameRow) {
        if (avoidDoubleSpaceOnSameRow) {
          final prevEndsWithWs =
              prevText != null &&
              prevText.isNotEmpty &&
              RegExp(r'\s$').hasMatch(prevText);
          final currStartsWithWs = RegExp(r'^\s').hasMatch(entry.text);
          if (!prevEndsWithWs && !currStartsWithWs) {
            buffer.write(sameRowSeparator);
          }
        } else {
          buffer.write(sameRowSeparator);
        }
      } else {
        buffer.write(nextRowSeparator);
      }
    }
    buffer.write(entry.text);
    prevRect = currRect;
    prevText = entry.text;
  }

  return SelectedContent(plainText: buffer.toString());
}

Rect? _selectableScreenRect(Selectable selectable) {
  try {
    final boxes = selectable.boundingBoxes;
    if (boxes.isEmpty) return null;
    Rect union = boxes.first;
    for (var i = 1; i < boxes.length; i++) {
      union = union.expandToInclude(boxes[i]);
    }
    return MatrixUtils.transformRect(selectable.getTransformTo(null), union);
  } catch (_) {
    return null;
  }
}
