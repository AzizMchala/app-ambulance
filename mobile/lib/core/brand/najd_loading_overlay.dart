import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'najd_logo.dart';

/// Overlay Glassmorphism (flou d'arrière-plan) affiché pendant la connexion (00:14 - 00:15).
///
/// Affiche une ambulance roulant rapidement vers la droite avec des lignes de vitesse,
/// un gyrophare animé et le texte « Connexion en cours... ».
class NajdLoadingOverlay extends StatefulWidget {
  const NajdLoadingOverlay({
    super.key,
    required this.visible,
    this.message = 'Connexion en cours...',
    this.subtitle = "Accès sécurisé à votre espace d'urgence",
  });

  final bool visible;
  final String message;
  final String subtitle;

  @override
  State<NajdLoadingOverlay> createState() => _NajdLoadingOverlayState();
}

class _NajdLoadingOverlayState extends State<NajdLoadingOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    if (widget.visible) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant NajdLoadingOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.visible && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedOpacity(
        opacity: widget.visible ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: widget.visible ? 10 : 0, sigmaY: widget.visible ? 10 : 0),
          child: Container(
            color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.56),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 340),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: isDark ? c.line : Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: c.action.withValues(alpha: 0.18),
                    blurRadius: 34,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 92,
                    width: 240,
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) {
                        final t = _controller.value;
                        final bounce = math.sin(t * math.pi * 4) * 1.8;
                        final siren = (math.sin(t * math.pi * 2) + 1) / 2;
                        final drift = math.sin(t * math.pi * 2) * 5;
                        return Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            // Lignes de vitesse et route animée vers la gauche.
                            Positioned.fill(
                              child: CustomPaint(
                                painter: _SpeedLinesAndRoadPainter(progress: t),
                              ),
                            ),
                            // Ambulance roulant rapidement vers la droite.
                            Transform.translate(
                              offset: Offset(drift + 10, bounce - 4),
                              child: Transform.rotate(
                                angle: -0.025,
                                child: SizedBox(
                                  width: 96,
                                  height: 72,
                                  child: CustomPaint(
                                    painter: NajdSideAmbulancePainter(
                                      wheelAngle: t * math.pi * 4,
                                      sirenGlow: siren,
                                      showGroundLine: false,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'BricolageGrotesque',
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: c.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpeedLinesAndRoadPainter extends CustomPainter {
  _SpeedLinesAndRoadPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Lignes de vitesse défilant vers la gauche derrière l'ambulance.
    final lineConfigs = [
      (y: h * 0.28, len: 38.0, phase: 0.0, color: NajdBrandColors.coral.withValues(alpha: 0.7)),
      (y: h * 0.42, len: 52.0, phase: 0.35, color: NajdBrandColors.charcoal.withValues(alpha: 0.25)),
      (y: h * 0.56, len: 42.0, phase: 0.68, color: NajdBrandColors.coral.withValues(alpha: 0.5)),
    ];

    for (final cfg in lineConfigs) {
      final p = (progress + cfg.phase) % 1.0;
      final startX = w * 0.42 - p * (w * 0.42 + cfg.len);
      final paint = Paint()
        ..color = cfg.color
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(startX, cfg.y), Offset(startX + cfg.len, cfg.y), paint);
    }

    // Route et tirets défilants sous l'ambulance.
    final roadY = h * 0.82;
    canvas.drawLine(
      Offset(0, roadY),
      Offset(w, roadY),
      Paint()
        ..color = const Color(0xFFE5E7EB)
        ..strokeWidth = 2,
    );

    final dashPaint = Paint()
      ..color = NajdBrandColors.coral.withValues(alpha: 0.45)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    const dashSpacing = 32.0;
    const dashWidth = 14.0;
    final offset = (progress * dashSpacing) % dashSpacing;
    for (var x = w - offset; x > -dashWidth; x -= dashSpacing) {
      canvas.drawLine(Offset(x, roadY + 6), Offset(x + dashWidth, roadY + 6), dashPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedLinesAndRoadPainter oldDelegate) => oldDelegate.progress != progress;
}
