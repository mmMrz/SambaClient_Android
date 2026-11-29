import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// A compact isometric NAS glyph: three drives, a status LED and two signal
/// arcs. Purely decorative, drawn at any size without assets.
class NasGlyph extends StatelessWidget {
  const NasGlyph({super.key, this.size = 92, this.connected = false});

  final double size;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.82,
      child: CustomPaint(
        painter: _NasPainter(connected: connected),
      ),
    );
  }
}

class _NasPainter extends CustomPainter {
  const _NasPainter({required this.connected});

  final bool connected;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 100;
    final left = 16 * unit;
    final top = 27 * unit;
    final width = 58 * unit;
    final height = 44 * unit;
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, width, height),
      Radius.circular(8 * unit),
    );

    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF2A394C),
            const Color(0xFF131B26),
          ],
        ).createShader(body.outerRect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3 * unit
        ..color = AppColors.amber.withValues(alpha: 0.35),
    );

    final slotPaint = Paint()
      ..color = AppColors.textSoft.withValues(alpha: 0.28)
      ..strokeWidth = 1.2 * unit
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y = top + (11 + i * 11) * unit;
      canvas.drawLine(
        Offset(left + 8 * unit, y),
        Offset(left + width - 20 * unit, y),
        slotPaint,
      );
      canvas.drawCircle(
        Offset(left + width - 11 * unit, y),
        2.1 * unit,
        Paint()
          ..color = i == 1 && connected
              ? AppColors.teal
              : AppColors.muted.withValues(alpha: 0.65),
      );
    }

    // Signal arcs stay inside the canvas: their centre sits just inside the
    // top-right corner instead of beyond it.
    final arcColor = connected
        ? AppColors.amber
        : AppColors.amber.withValues(alpha: 0.55);
    final center = Offset(left + width - 10 * unit, top + 2 * unit);
    for (var i = 1; i <= 2; i++) {
      final radius = (10 + i * 8) * unit;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi * 0.55,
        math.pi * 0.52,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = (2.1 - i * 0.35) * unit
          ..color = arcColor.withValues(alpha: connected ? 0.95 : 0.6),
      );
    }

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(left + width / 2, top + height + 6 * unit),
        width: width * 0.8,
        height: 5 * unit,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.4),
    );
  }

  @override
  bool shouldRepaint(covariant _NasPainter oldDelegate) =>
      oldDelegate.connected != connected;
}

/// Empty-directory illustration: an open folder outline with a few drifting
/// file cards, no bitmap assets needed.
class EmptyFolderArt extends StatelessWidget {
  const EmptyFolderArt({super.key, this.size = 150});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.78,
      child: CustomPaint(painter: const _EmptyFolderPainter()),
    );
  }
}

class _EmptyFolderPainter extends CustomPainter {
  const _EmptyFolderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 100;
    final folder = RRect.fromRectAndRadius(
      Rect.fromLTWH(20 * unit, 34 * unit, 60 * unit, 40 * unit),
      Radius.circular(7 * unit),
    );
    final tab = RRect.fromRectAndRadius(
      Rect.fromLTWH(20 * unit, 25 * unit, 26 * unit, 18 * unit),
      Radius.circular(6 * unit),
    );

    canvas.drawRRect(
      folder,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.amber.withValues(alpha: 0.16),
            AppColors.amber.withValues(alpha: 0.04),
          ],
        ).createShader(folder.outerRect),
    );
    canvas.drawRRect(tab, Paint()..color = AppColors.amber.withValues(alpha: 0.18));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * unit
      ..color = AppColors.amber.withValues(alpha: 0.55);
    canvas.drawRRect(folder, stroke);
    canvas.drawRRect(tab, stroke);

    final cardPaint = Paint()..color = AppColors.lineSoft;
    for (final entry in [
      (Offset(58 * unit, 20 * unit), 0.7),
      (Offset(72 * unit, 15 * unit), 0.45),
      (Offset(70 * unit, 26 * unit), 0.32),
    ]) {
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(entry.$1.dx, entry.$1.dy, 12 * unit, 15 * unit),
        Radius.circular(3 * unit),
      );
      canvas.drawRRect(rect, cardPaint);
      canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 * unit
          ..color = Colors.white.withValues(alpha: entry.$2 * 0.3),
      );
    }

    final dot = Paint()..color = AppColors.teal.withValues(alpha: 0.7);
    canvas.drawCircle(Offset(34 * unit, 17 * unit), 1.8 * unit, dot);
    canvas.drawCircle(Offset(43 * unit, 12 * unit), 1.2 * unit, dot);
    canvas.drawCircle(Offset(31 * unit, 20 * unit), 1 * unit, dot);
  }

  @override
  bool shouldRepaint(covariant _EmptyFolderPainter oldDelegate) => false;
}
