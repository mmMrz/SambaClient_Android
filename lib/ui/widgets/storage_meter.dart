import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../theme/app_theme.dart';
import '../../util/format.dart';
import 'common.dart';

/// Share capacity strip: used/free bytes and a slim usage bar.
class StorageMeter extends StatelessWidget {
  const StorageMeter({super.key, required this.usage, this.compact = false});

  final SmbDiskUsage usage;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ratio = usage.usedRatio;
    final hot = ratio >= 0.9;
    final accent = hot ? AppColors.danger : AppColors.amber;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Eyebrow('STORAGE', color: AppColors.muted),
            const Spacer(),
            Text(
              '${formatBytes(usage.usedBytes)} / ${formatBytes(usage.totalBytes)}',
              style: AppText.monoStrong.copyWith(
                color: hot ? AppColors.danger : AppColors.textSoft,
              ),
            ),
          ],
        ),
        SizedBox(height: compact ? 6 : 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 6,
            child: Stack(
              children: [
                Container(color: const Color(0xFF1B2634)),
                FractionallySizedBox(
                  widthFactor: ratio.clamp(0.03, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent.withValues(alpha: 0.55),
                          accent,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!compact) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Text(
                '已用 ${formatBytes(usage.usedBytes)}',
                style: AppText.mono,
              ),
              const SizedBox(width: 14),
              Text(
                '剩余 ${formatBytes(usage.freeBytes)}',
                style: AppText.mono,
              ),
              const Spacer(),
              Text(
                '${(ratio * 100).toStringAsFixed(1)}%',
                style: AppText.mono.copyWith(color: accent),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
