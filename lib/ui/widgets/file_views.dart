import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../theme/app_theme.dart';
import '../../util/file_kind.dart';
import '../../util/format.dart';
import 'common.dart';

class FileRow extends StatelessWidget {
  const FileRow({
    super.key,
    required this.entry,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
    this.thumbnail,
  });

  final SmbEntry entry;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMore;

  /// Decoded image bytes for a live preview; null shows the file-type icon.
  final Uint8List? thumbnail;

  @override
  Widget build(BuildContext context) {
    final kind = fileKindOf(entry.name, isDirectory: entry.isDirectory);
    final tint = tintFor(kind);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(14),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            padding: const EdgeInsets.fromLTRB(10, 9, 4, 9),
            decoration: BoxDecoration(
              color: selected
                  ? AppColors.amber.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? AppColors.amber.withValues(alpha: 0.32)
                    : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                _EntryGlyph(
                  kind: kind,
                  tint: tint,
                  size: 44,
                  radius: 13,
                  thumbnail: thumbnail,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          height: 1.25,
                          fontWeight:
                              entry.isDirectory ? FontWeight.w600 : FontWeight.w500,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        entry.isDirectory
                            ? '文件夹 · ${formatDate(entry.modified)}'
                            : '${formatBytes(entry.size)} · ${formatDate(entry.modified)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.mono,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (selectionMode)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 150),
                      child: Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        key: ValueKey(selected),
                        size: 21,
                        color: selected ? AppColors.amber : AppColors.muted,
                      ),
                    ),
                  )
                else
                  IconButton(
                    onPressed: onMore,
                    tooltip: '更多操作',
                    icon: const Icon(Icons.more_vert_rounded, size: 19),
                    color: AppColors.muted,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FileGridTile extends StatelessWidget {
  const FileGridTile({
    super.key,
    required this.entry,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onMore,
    this.thumbnail,
  });

  final SmbEntry entry;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMore;

  /// Decoded image bytes for a live preview; null shows the file-type icon.
  final Uint8List? thumbnail;

  @override
  Widget build(BuildContext context) {
    final kind = fileKindOf(entry.name, isDirectory: entry.isDirectory);
    final tint = tintFor(kind);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: selected
                ? AppColors.amber.withValues(alpha: 0.08)
                : AppColors.surface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? AppColors.amber.withValues(alpha: 0.35)
                  : AppColors.line,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _GridPreview(
                      kind: kind,
                      tint: tint,
                      thumbnail: thumbnail,
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: _OverlayChip(
                        onTap: selectionMode ? null : onMore,
                        child: Icon(
                          selectionMode
                              ? (selected
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded)
                              : Icons.more_horiz_rounded,
                          size: 17,
                          color: selectionMode && selected
                              ? AppColors.amber
                              : AppColors.textSoft,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 8, 11, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.25,
                        fontWeight: entry.isDirectory
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      entry.isDirectory ? '文件夹' : formatBytes(entry.size),
                      style: AppText.mono.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows a real image preview when bytes are available, otherwise the
/// file-type icon badge.
class _EntryGlyph extends StatelessWidget {
  const _EntryGlyph({
    required this.kind,
    required this.tint,
    required this.size,
    required this.radius,
    required this.thumbnail,
  });

  final FileKind kind;
  final Color tint;
  final double size;
  final double radius;
  final Uint8List? thumbnail;

  @override
  Widget build(BuildContext context) {
    final bytes = thumbnail;
    final fallback = IconBadge(
      icon: iconFor(kind),
      color: tint,
      size: size,
      radius: radius,
    );
    if (bytes == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.memory(
        bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        cacheWidth: (size * 3).round(),
        filterQuality: FilterQuality.low,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

/// Full-bleed preview for a grid card: the image itself when loaded, otherwise
/// a tinted panel with a large centred glyph.
class _GridPreview extends StatelessWidget {
  const _GridPreview({
    required this.kind,
    required this.tint,
    required this.thumbnail,
  });

  final FileKind kind;
  final Color tint;
  final Uint8List? thumbnail;

  @override
  Widget build(BuildContext context) {
    final placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tint.withValues(alpha: 0.18),
            tint.withValues(alpha: 0.04),
          ],
        ),
      ),
      child: Center(
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: tint.withValues(alpha: 0.10),
            shape: BoxShape.circle,
          ),
          child: Icon(iconFor(kind), size: 30, color: tint),
        ),
      ),
    );
    final bytes = thumbnail;
    if (bytes == null) return placeholder;
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      cacheWidth: 480,
      filterQuality: FilterQuality.low,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

/// Small translucent circular control floating over a grid preview.
class _OverlayChip extends StatelessWidget {
  const _OverlayChip({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF04060A).withValues(alpha: 0.58),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(padding: const EdgeInsets.all(5), child: child),
      ),
    );
  }
}

/// Placeholder rows shown while the first directory listing arrives.
class FileListSkeleton extends StatefulWidget {
  const FileListSkeleton({super.key});

  @override
  State<FileListSkeleton> createState() => _FileListSkeletonState();
}

class _FileListSkeletonState extends State<FileListSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 0.9).animate(_pulse),
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        itemCount: 7,
        separatorBuilder: (_, __) => const SizedBox(height: 4),
        itemBuilder: (_, index) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FractionallySizedBox(
                      widthFactor: 0.35 + (index % 3) * 0.15,
                      child: Container(
                        height: 11,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    FractionallySizedBox(
                      widthFactor: 0.22 + (index % 2) * 0.12,
                      child: Container(
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
