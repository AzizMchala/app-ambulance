import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Peintre réutilisable du plan de rues minimaliste NAJD'ALERTE.
///
/// Utilisé en plein contraste sur le Splash Screen, puis prolongé en motif
/// d'arrière-plan discret sur l'écran de connexion pour assurer une continuité visuelle.
class NajdStreetsMapPainter extends CustomPainter {
  NajdStreetsMapPainter({
    required this.scrollProgress,
    this.subtle = false,
    this.isDark = false,
  });

  final double scrollProgress;
  final bool subtle;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final blockColor = subtle
        ? (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white.withValues(alpha: 0.28))
        : (isDark ? const Color(0xFF181B22) : const Color(0xFFF7F8FA));
    final roadColor = subtle
        ? (isDark ? Colors.white.withValues(alpha: 0.07) : Colors.white.withValues(alpha: 0.34))
        : (isDark ? const Color(0xFF20242E) : const Color(0xFFECEEF3));
    final avenueColor = subtle
        ? (isDark ? Colors.white.withValues(alpha: 0.09) : Colors.white.withValues(alpha: 0.42))
        : (isDark ? const Color(0xFF262B38) : const Color(0xFFE6E9F0));
    final edgeColor = subtle
        ? const Color(0xFFEF533B).withValues(alpha: isDark ? 0.18 : 0.12)
        : (isDark ? const Color(0xFF313748) : const Color(0xFFE1E4EC));

    final blockPaint = Paint()..color = blockColor;
    final roadPaint = Paint()..color = roadColor;
    final avenuePaint = Paint()..color = avenueColor;
    final edgePaint = Paint()
      ..color = edgeColor
      ..strokeWidth = subtle ? 1.0 : 1.2
      ..style = PaintingStyle.stroke;

    const blockPatternHeight = 240.0;
    final scrollY = scrollProgress * blockPatternHeight;

    final mainRoadWidth = math.min(92.0, w * 0.24);
    final mainRoadLeft = (w - mainRoadWidth) / 2;
    final mainRoadRight = mainRoadLeft + mainRoadWidth;

    for (var baseY = -blockPatternHeight + (scrollY % blockPatternHeight);
        baseY < h + blockPatternHeight;
        baseY += blockPatternHeight) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(18, baseY + 18, math.max(24, mainRoadLeft - 42), 96),
          const Radius.circular(14),
        ),
        blockPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(18, baseY + 134, math.max(24, mainRoadLeft - 42), 86),
          const Radius.circular(14),
        ),
        blockPaint,
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(mainRoadRight + 24, baseY + 18, math.max(24, w - mainRoadRight - 42), 88),
          const Radius.circular(14),
        ),
        blockPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(mainRoadRight + 24, baseY + 126, math.max(24, w - mainRoadRight - 42), 94),
          const Radius.circular(14),
        ),
        blockPaint,
      );

      canvas.drawRect(Rect.fromLTWH(0, baseY + 114, w, 16), roadPaint);
    }

    if (mainRoadLeft > 64) {
      canvas.drawRect(Rect.fromLTWH(mainRoadLeft * 0.42, 0, 14, h), roadPaint);
    }
    if (w - mainRoadRight > 64) {
      canvas.drawRect(Rect.fromLTWH(mainRoadRight + (w - mainRoadRight) * 0.56, 0, 14, h), roadPaint);
    }

    canvas.drawRect(Rect.fromLTWH(mainRoadLeft, 0, mainRoadWidth, h), avenuePaint);
    canvas.drawLine(Offset(mainRoadLeft, 0), Offset(mainRoadLeft, h), edgePaint);
    canvas.drawLine(Offset(mainRoadRight, 0), Offset(mainRoadRight, h), edgePaint);

    final centerPaint = Paint()
      ..color = subtle
          ? (isDark ? Colors.white.withValues(alpha: 0.14) : Colors.white.withValues(alpha: 0.55))
          : (isDark ? Colors.white.withValues(alpha: 0.28) : Colors.white.withValues(alpha: 0.92))
      ..strokeWidth = subtle ? 2.2 : 3
      ..strokeCap = StrokeCap.round;

    const dashHeight = 22.0;
    const dashGap = 24.0;
    const dashStep = dashHeight + dashGap;
    final dashOffset = (scrollProgress * blockPatternHeight) % dashStep;
    final centerX = w / 2;

    for (var y = -dashStep + dashOffset; y < h + dashStep; y += dashStep) {
      canvas.drawLine(Offset(centerX, y), Offset(centerX, y + dashHeight), centerPaint);
    }
  }

  @override
  bool shouldRepaint(covariant NajdStreetsMapPainter oldDelegate) =>
      oldDelegate.scrollProgress != scrollProgress ||
      oldDelegate.subtle != subtle ||
      oldDelegate.isDark != isDark;
}
