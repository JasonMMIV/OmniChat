import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../pages/image_viewer_page.dart';

/// Images produced by `generate_image` during one assistant turn.
///
/// Rendered inside the assistant message bubble (not the tool card), so the
/// result reads as an image the assistant sent and survives the folded process
/// group. Tapping opens the shared image viewer.
class GeneratedImagesInline extends StatelessWidget {
  const GeneratedImagesInline({super.key, required this.paths});

  /// Local file paths, in tool-call order. Empty renders nothing.
  final List<String> paths;

  Future<void> _openViewer(BuildContext context, int index) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ImageViewerPage(images: paths, initialIndex: index),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (paths.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < paths.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Semantics(
            image: true,
            button: true,
            label: l10n.chatMessageWidgetGeneratedImage,
            child: IosCardPress(
              borderRadius: BorderRadius.circular(14),
              onTap: () => _openViewer(context, i),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  constraints: const BoxConstraints(
                    maxWidth: 520,
                    maxHeight: 360,
                  ),
                  color: isDark
                      ? Colors.white.withOpacity(0.06)
                      : const Color(0xFFF4F4F6),
                  child: Image.file(
                    File(paths[i]),
                    fit: BoxFit.contain,
                    cacheWidth: 1400,
                    errorBuilder: (_, _, _) => Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Lucide.ImageOff, size: 14, color: cs.outline),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              p.basename(paths[i]),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: cs.outline),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
