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
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.amber.withValues(alpha: 0.08)
                : AppColors.surface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? AppColors.amber.withValues(alpha: 0.35)
                  : AppColors.line,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _EntryGlyph(
                    kind: kind,
                    tint: tint,
                    size: 42,
                    radius: 12,
                    thumbnail: thumbnail,
                  ),
                  const Spacer(),
                  if (selectionMode)
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 19,
                      color: selected ? AppColors.amber : AppColors.muted,
                    )
                  else
                    InkResponse(
                      onTap: onMore,
                      radius: 18,
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          Icons.more_horiz_rounded,
                          size: 19,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              Text(
                entry.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  fontWeight:
                      entry.isDirectory ? FontWeight.w600 : FontWeight.w500,
                  color: AppColors.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                entry.isDirectory
                    ? '文件夹'
                    : formatBytes(entry.size),
                style: AppText.mono.copyWith(fontSize: 10.5),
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
