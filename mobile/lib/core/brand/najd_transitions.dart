import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Transition fluide Fade + Slide utilisant [PageRouteBuilder] pour les routes NAJD'ALERTE.
PageRouteBuilder<T> buildNajdFadeSlideRoute<T>({
  required WidgetBuilder builder,
  Duration duration = const Duration(milliseconds: 420),
  Offset beginOffset = const Offset(0, 0.06),
}) {
  return PageRouteBuilder<T>(
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (context, animation, secondaryAnimation) => builder(context),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: const Cubic(0.22, 1, 0.36, 1));
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Icône vectorielle officielle Google (« G » multicolore) pour le bouton de connexion sociale.
class GoogleVectorIcon extends StatelessWidget {
  const GoogleVectorIcon({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _GoogleGPainter()),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w * 0.42;
    final strokeWidth = w * 0.19;
    final rect = Rect.fromCircle(center: center, radius: radius);

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Bleu (droite)
    canvas.drawArc(rect, -0.35, 1.15, false, arcPaint(const Color(0xFF4285F4)));
    // Vert (bas)
    canvas.drawArc(rect, 0.80, 1.45, false, arcPaint(const Color(0xFF34A853)));
    // Jaune (gauche)
    canvas.drawArc(rect, 2.25, 1.15, false, arcPaint(const Color(0xFFFBBC05)));
    // Rouge (haut)
    canvas.drawArc(rect, 3.40, 1.85, false, arcPaint(const Color(0xFFEA4335)));

    // Barre horizontale du G.
    canvas.drawLine(
      Offset(w * 0.50, h * 0.50),
      Offset(w * 0.90, h * 0.50),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = strokeWidth * 0.95
        ..strokeCap = StrokeCap.butt,
    );

    // Léger chanfrein en haut à droite pour épouser l'arc rouge.
    canvas.drawCircle(
      Offset(w * 0.50 + math.cos(-0.2) * radius, h * 0.50 + math.sin(-0.2) * radius),
      0,
      Paint(),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
