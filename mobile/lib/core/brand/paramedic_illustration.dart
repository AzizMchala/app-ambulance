import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'najd_logo.dart';

/// Illustration moderne style 3D doux d'un secouriste/ambulancier souriant
/// tenant une trousse de secours, conçue pour le header de la page de connexion.
class ParamedicIllustration extends StatefulWidget {
  const ParamedicIllustration({super.key, this.size = 156});

  final double size;

  @override
  State<ParamedicIllustration> createState() => _ParamedicIllustrationState();
}

class _ParamedicIllustrationState extends State<ParamedicIllustration> with SingleTickerProviderStateMixin {
  late final AnimationController _bobController;

  @override
  void initState() {
    super.initState();
    _bobController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..forward();
  }

  @override
  void dispose() {
    _bobController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _bobController,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(_bobController.value);
        final offset = (1 - t) * 14 + math.sin(t * math.pi) * 4;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, offset),
            child: child,
          ),
        );
      },
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: CustomPaint(painter: _Paramedic3DPainter()),
      ),
    );
  }
}

class _Paramedic3DPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    double sx(double x) => (x / 160) * w;
    double sy(double y) => (y / 160) * h;

    // Halo lumineux doux derrière le personnage.
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.72),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: Offset(sx(86), sy(78)), radius: sx(70)));
    canvas.drawCircle(Offset(sx(86), sy(78)), sx(70), haloPaint);

    // Ombre douce au sol.
    canvas.drawOval(
      Rect.fromCenter(center: Offset(sx(84), sy(146)), width: sx(94), height: sy(14)),
      Paint()..color = NajdBrandColors.coral.withValues(alpha: 0.18),
    );

    // Buste / uniforme corail avec ombrage 3D doux.
    final torsoRect = RRect.fromRectAndCorners(
      Rect.fromLTRB(sx(48), sy(82), sx(118), sy(144)),
      topLeft: Radius.circular(sx(26)),
      topRight: Radius.circular(sx(26)),
      bottomLeft: Radius.circular(sx(14)),
      bottomRight: Radius.circular(sx(14)),
    );
    final torsoShader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFF725B), NajdBrandColors.coral, Color(0xFFD13C24)],
    ).createShader(torsoRect.outerRect);
    canvas.drawRRect(torsoRect, Paint()..shader = torsoShader);

    // Bandes réfléchissantes blanches de l'uniforme.
    final stripePaint = Paint()..color = Colors.white.withValues(alpha: 0.9);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(sx(52), sy(118), sx(114), sy(125)), Radius.circular(sx(4))),
      stripePaint,
    );

    // Col blanc et stéthoscope.
    final collarPath = Path()
      ..moveTo(sx(68), sy(82))
      ..lineTo(sx(83), sy(96))
      ..lineTo(sx(98), sy(82))
      ..close();
    canvas.drawPath(collarPath, Paint()..color = Colors.white);

    final stethoPaint = Paint()
      ..color = NajdBrandColors.charcoal
      ..style = PaintingStyle.stroke
      ..strokeWidth = sx(3.4)
      ..strokeCap = StrokeCap.round;
    final stethoPath = Path()
      ..moveTo(sx(67), sy(84))
      ..quadraticBezierTo(sx(62), sy(104), sx(76), sy(108))
      ..quadraticBezierTo(sx(98), sy(110), sx(98), sy(84));
    canvas.drawPath(stethoPath, stethoPaint);
    canvas.drawCircle(Offset(sx(76), sy(110)), sx(4.5), Paint()..color = const Color(0xFFE5E7EB));
    canvas.drawCircle(
      Offset(sx(76), sy(110)),
      sx(4.5),
      Paint()
        ..color = NajdBrandColors.charcoal
        ..style = PaintingStyle.stroke
        ..strokeWidth = sx(1.6),
    );

    // Cou & Visage stylisé 3D doux.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(sx(75), sy(72), sx(91), sy(88)), Radius.circular(sx(6))),
      Paint()..color = const Color(0xFFF3C3A3),
    );

    final faceRect = Rect.fromCircle(center: Offset(sx(83), sy(56)), radius: sx(22));
    final facePaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.3, -0.4),
        radius: 0.95,
        colors: [Color(0xFFFFDFC7), Color(0xFFF6C29F)],
      ).createShader(faceRect);
    canvas.drawCircle(Offset(sx(83), sy(56)), sx(22), facePaint);

    // Joues douces, yeux amicaux et sourire.
    canvas.drawCircle(Offset(sx(72), sy(61)), sx(3.4), Paint()..color = const Color(0xFFFF9E8A).withValues(alpha: 0.45));
    canvas.drawCircle(Offset(sx(94), sy(61)), sx(3.4), Paint()..color = const Color(0xFFFF9E8A).withValues(alpha: 0.45));

    final eyePaint = Paint()..color = NajdBrandColors.charcoal;
    canvas.drawCircle(Offset(sx(76), sy(55)), sx(2.3), eyePaint);
    canvas.drawCircle(Offset(sx(90), sy(55)), sx(2.3), eyePaint);

    final smilePaint = Paint()
      ..color = NajdBrandColors.charcoal
      ..style = PaintingStyle.stroke
      ..strokeWidth = sx(2.2)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(center: Offset(sx(83), sy(60)), width: sx(12), height: sy(8)),
      0.15,
      math.pi - 0.3,
      false,
      smilePaint,
    );

    // Casque / casquette de secouriste blanc & corail avec emblème.
    final capPath = Path()
      ..moveTo(sx(60), sy(50))
      ..quadraticBezierTo(sx(62), sy(26), sx(84), sy(26))
      ..quadraticBezierTo(sx(105), sy(26), sx(106), sy(48))
      ..lineTo(sx(58), sy(50))
      ..close();
    canvas.drawPath(
      capPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFEDF0F5)],
        ).createShader(Rect.fromLTRB(sx(58), sy(26), sx(106), sy(50))),
    );
    // Visière corail.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(sx(56), sy(45), sx(108), sy(52)), Radius.circular(sx(4))),
      Paint()..color = NajdBrandColors.coral,
    );
    // Petit badge croix sur le casque.
    final capBadgeCenter = Offset(sx(83), sy(36));
    canvas.drawCircle(capBadgeCenter, sx(6.5), Paint()..color = NajdBrandColors.coral);
    canvas.drawRect(
      Rect.fromCenter(center: capBadgeCenter, width: sx(7), height: sy(2.3)),
      Paint()..color = Colors.white,
    );
    canvas.drawRect(
      Rect.fromCenter(center: capBadgeCenter, width: sx(2.3), height: sy(7)),
      Paint()..color = Colors.white,
    );

    // Bras droit levé en signe d'accueil.
    final wavingArm = Path()
      ..moveTo(sx(112), sy(94))
      ..quadraticBezierTo(sx(130), sy(86), sx(135), sy(72))
      ..lineTo(sx(126), sy(68))
      ..quadraticBezierTo(sx(120), sy(78), sx(108), sy(86))
      ..close();
    canvas.drawPath(wavingArm, Paint()..color = NajdBrandColors.coral);
    canvas.drawCircle(Offset(sx(132), sy(67)), sx(6.5), Paint()..color = const Color(0xFFF6C29F));

    // Bras gauche tenant la trousse de secours.
    final kitArm = Path()
      ..moveTo(sx(52), sy(94))
      ..quadraticBezierTo(sx(38), sy(108), sx(44), sy(118))
      ..lineTo(sx(54), sy(114))
      ..quadraticBezierTo(sx(50), sy(104), sx(58), sy(96))
      ..close();
    canvas.drawPath(kitArm, Paint()..color = const Color(0xFFE04831));

    // Trousse de secours 3D blanche avec croix corail.
    final kitShadow = RRect.fromRectAndRadius(
      Rect.fromLTRB(sx(20), sy(112), sx(66), sy(146)),
      Radius.circular(sx(9)),
    );
    canvas.drawRRect(
      kitShadow.shift(Offset(sx(2), sy(3))),
      Paint()..color = NajdBrandColors.charcoal.withValues(alpha: 0.14),
    );
    // Poignée de la trousse.
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTRB(sx(35), sy(104), sx(51), sy(115)), Radius.circular(sx(4))),
      Paint()
        ..color = NajdBrandColors.charcoal
        ..style = PaintingStyle.stroke
        ..strokeWidth = sx(3.2),
    );
    // Corps de la trousse.
    canvas.drawRRect(
      kitShadow,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFF1F3F6)],
        ).createShader(kitShadow.outerRect),
    );
    canvas.drawRRect(
      kitShadow,
      Paint()
        ..color = const Color(0xFFD6DAE2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = sx(1.4),
    );
    // Croix corail sur la trousse.
    final kitCenter = Offset(sx(43), sy(129));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: kitCenter, width: sx(16), height: sy(5.5)), Radius.circular(sx(2))),
      Paint()..color = NajdBrandColors.coral,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: kitCenter, width: sx(5.5), height: sy(16)), Radius.circular(sx(2))),
      Paint()..color = NajdBrandColors.coral,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
