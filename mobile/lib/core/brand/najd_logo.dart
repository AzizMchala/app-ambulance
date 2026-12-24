import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Couleurs officielles de la marque NAJD'ALERTE.
abstract final class NajdBrandColors {
  static const Color coral = Color(0xFFEF533B);
  static const Color coralDark = Color(0xFFD93E26);
  static const Color charcoal = Color(0xFF222222);
  static const Color white = Color(0xFFFFFFFF);
  static const Color cardSurface = Color(0xFFF7F8FA);
  static const Color peachStart = Color(0xFFFFF1ED);
  static const Color peachEnd = Color(0xFFFFD5C9);
}

/// Tags Hero partagés entre le Splash Screen et le header de connexion.
const String najdAmbulanceHeroTag = 'najd-ambulance-hero';
const String najdBrandTitleHeroTag = 'najd-brand-title-hero';

/// Variantes d'affichage du logo NAJD'ALERTE.
enum NajdLogoVariant { horizontal, stacked, markOnly }

/// Logo officiel NAJD'ALERTE (« Your Emergency Partner »).
///
/// Peut afficher l'image PNG du logo (`assets/images/najd_alerte_logo.png`) via
/// [useImageAsset] ou le rendu vectoriel haute précision adapté aux fonds colorés.
class NajdAlerteLogo extends StatelessWidget {
  const NajdAlerteLogo({
    super.key,
    this.variant = NajdLogoVariant.horizontal,
    this.markSize = 44,
    this.useImageAsset = false,
    this.showTagline = true,
    this.enableHero = false,
  });

  final NajdLogoVariant variant;
  final double markSize;
  final bool useImageAsset;
  final bool showTagline;
  final bool enableHero;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (useImageAsset && variant == NajdLogoVariant.stacked) {
      return Image.asset(
        'assets/images/najd_alerte_logo.png',
        width: markSize * 2.4,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => _buildVectorLockup(isDark),
      );
    }
    return _buildVectorLockup(isDark);
  }

  Widget _buildVectorLockup(bool isDark) {
    final mark = SizedBox(
      width: markSize * 1.25,
      height: markSize,
      child: CustomPaint(painter: NajdSideAmbulancePainter()),
    );

    if (variant == NajdLogoVariant.markOnly) return mark;

    final titleColor = isDark ? NajdBrandColors.white : NajdBrandColors.charcoal;

    final titleStyle = TextStyle(
      fontFamily: 'BricolageGrotesque',
      fontSize: variant == NajdLogoVariant.stacked ? 24 : 18,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
      height: 1.05,
      color: titleColor,
    );

    final taglineStyle = TextStyle(
      fontFamily: 'InstrumentSans',
      fontSize: variant == NajdLogoVariant.stacked ? 13 : 11,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.2,
      color: NajdBrandColors.coral,
    );

    if (variant == NajdLogoVariant.stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          const SizedBox(height: 8),
          Text("NAJD'ALERTE", style: titleStyle),
          if (showTagline) ...[
            const SizedBox(height: 2),
            Text('Your Emergency Partner', style: taglineStyle),
          ],
        ],
      );
    }

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: NajdBrandColors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: NajdBrandColors.charcoal.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SizedBox(
        width: markSize,
        height: markSize * 0.78,
        child: CustomPaint(painter: NajdSideAmbulancePainter()),
      ),
    );

    final titleColumn = Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text("NAJD'ALERTE", style: titleStyle),
          if (showTagline) Text('Your Emergency Partner', style: taglineStyle),
        ],
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (enableHero)
          Hero(
            tag: najdAmbulanceHeroTag,
            flightShuttleBuilder: _ambulanceShuttleBuilder,
            child: badge,
          )
        else
          badge,
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: enableHero
                ? Hero(tag: najdBrandTitleHeroTag, child: titleColumn)
                : titleColumn,
          ),
        ),
      ],
    );
  }

  static Widget _ambulanceShuttleBuilder(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection flightDirection,
    BuildContext fromHeroContext,
    BuildContext toHeroContext,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: const Cubic(0.22, 1, 0.36, 1));
    return AnimatedBuilder(
      animation: curved,
      builder: (context, _) {
        final t = flightDirection == HeroFlightDirection.push ? curved.value : 1 - curved.value;
        return Material(
          type: MaterialType.transparency,
          child: Center(
            child: Container(
              padding: EdgeInsets.all(6 * t),
              decoration: BoxDecoration(
                color: NajdBrandColors.white.withValues(alpha: 0.92 * t),
                borderRadius: BorderRadius.circular(14 * t + 20 * (1 - t)),
                boxShadow: [
                  BoxShadow(
                    color: NajdBrandColors.charcoal.withValues(alpha: 0.08),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: Transform.rotate(
                      angle: t * 0.65,
                      child: SizedBox(
                        width: 56,
                        height: 96,
                        child: CustomPaint(painter: NajdTopDownAmbulancePainter(sirenPhase: t)),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: SizedBox(
                      width: 44,
                      height: 34,
                      child: CustomPaint(painter: NajdSideAmbulancePainter(sirenGlow: 1 - t)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Peintre vectoriel de l'ambulance de profil du logo NAJD'ALERTE.
///
/// Reproduit fidèlement le style épuré : contour charbon `#222222`, panneau corail `#EF533B`,
/// croix médicale blanche, porte latérale détaillée, gyrophare et roues avec moyeux corail.
class NajdSideAmbulancePainter extends CustomPainter {
  NajdSideAmbulancePainter({
    this.wheelAngle = 0,
    this.sirenGlow = 0,
    this.showGroundLine = true,
  });

  final double wheelAngle;
  final double sirenGlow;
  final bool showGroundLine;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeW = math.max(1.8, w * 0.032);

    final outlinePaint = Paint()
      ..color = NajdBrandColors.charcoal
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final coralFill = Paint()
      ..color = NajdBrandColors.coral
      ..style = PaintingStyle.fill;

    final whiteFill = Paint()
      ..color = NajdBrandColors.white
      ..style = PaintingStyle.fill;

    // Coordonnées normalisées basées sur une grille 120 x 90.
    double sx(double x) => (x / 120) * w;
    double sy(double y) => (y / 90) * h;

    // Halo du gyrophare si animé.
    if (sirenGlow > 0.01) {
      final glowPaint = Paint()
        ..color = NajdBrandColors.coral.withValues(alpha: 0.35 * sirenGlow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(Offset(sx(77), sy(10)), sx(12 + 4 * sirenGlow), glowPaint);
    }

    // Gyrophare sur le toit.
    final sirenRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(sx(70), sy(7), sx(84), sy(14)),
      Radius.circular(sx(3)),
    );
    canvas.drawRRect(sirenRect, sirenGlow > 0.5 ? coralFill : whiteFill);
    canvas.drawRRect(sirenRect, outlinePaint);

    // Silhouette principale de la carrosserie.
    final bodyPath = Path()
      ..moveTo(sx(18), sy(16))
      ..lineTo(sx(78), sy(16))
      ..quadraticBezierTo(sx(85), sy(16), sx(89), sy(22))
      ..lineTo(sx(108), sy(48))
      ..quadraticBezierTo(sx(110), sy(52), sx(110), sy(57))
      ..lineTo(sx(110), sy(64))
      ..lineTo(sx(12), sy(64))
      ..lineTo(sx(12), sy(22))
      ..quadraticBezierTo(sx(12), sy(16), sx(18), sy(16))
      ..close();

    canvas.drawPath(bodyPath, whiteFill);

    // Panneau corail supérieur de la caisse arrière & capot.
    final coralBand = Path()
      ..moveTo(sx(16), sy(20))
      ..lineTo(sx(77), sy(20))
      ..quadraticBezierTo(sx(83), sy(20), sx(86), sy(25))
      ..lineTo(sx(98), sy(43))
      ..lineTo(sx(106), sy(54))
      ..lineTo(sx(16), sy(54))
      ..close();
    canvas.drawPath(coralBand, coralFill);

    // Zone cabine blanche entourant le pare-brise.
    final cabArea = RRect.fromRectAndRadius(
      Rect.fromLTRB(sx(75), sy(26), sx(98), sy(64)),
      Radius.circular(sx(4)),
    );
    canvas.drawRRect(cabArea, whiteFill);

    // Pare-brise + bande corail sur le capot.
    final cabCoral = Rect.fromLTRB(sx(78), sy(44), sx(105), sy(54));
    canvas.drawRect(cabCoral, coralFill);

    final windshield = Path()
      ..moveTo(sx(78), sy(29))
      ..lineTo(sx(87), sy(29))
      ..lineTo(sx(97), sy(43))
      ..lineTo(sx(78), sy(43))
      ..close();
    canvas.drawPath(windshield, whiteFill);
    canvas.drawPath(windshield, outlinePaint);

    // Contour principal de la carrosserie.
    canvas.drawPath(bodyPath, outlinePaint);

    // Porte latérale centrale.
    final doorRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(sx(49), sy(22), sx(69), sy(64)),
      Radius.circular(sx(3)),
    );
    canvas.drawRRect(doorRect, outlinePaint);

    // Lignes et points décoratifs sur la porte.
    final detailPaint = Paint()
      ..color = NajdBrandColors.charcoal
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, strokeW * 0.65)
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(sx(54), sy(28)), Offset(sx(64), sy(28)), detailPaint);
    canvas.drawLine(Offset(sx(54), sy(33)), Offset(sx(61), sy(33)), detailPaint);
    canvas.drawLine(Offset(sx(54), sy(42)), Offset(sx(64), sy(42)), detailPaint);
    for (final dx in [54.0, 59.0, 64.0]) {
      canvas.drawCircle(Offset(sx(dx), sy(37.5)), sx(1.1), Paint()..color = NajdBrandColors.charcoal);
    }

    // Croix médicale blanche bordée de charbon sur le côté gauche.
    final crossArm = sx(5.5);
    final cx = sx(30);
    final cy = sy(37);
    final crossPath = Path()
      ..moveTo(cx - crossArm * 0.45, cy - crossArm)
      ..lineTo(cx + crossArm * 0.45, cy - crossArm)
      ..lineTo(cx + crossArm * 0.45, cy - crossArm * 0.45)
      ..lineTo(cx + crossArm, cy - crossArm * 0.45)
      ..lineTo(cx + crossArm, cy + crossArm * 0.45)
      ..lineTo(cx + crossArm * 0.45, cy + crossArm * 0.45)
      ..lineTo(cx + crossArm * 0.45, cy + crossArm)
      ..lineTo(cx - crossArm * 0.45, cy + crossArm)
      ..lineTo(cx - crossArm * 0.45, cy + crossArm * 0.45)
      ..lineTo(cx - crossArm, cy + crossArm * 0.45)
      ..lineTo(cx - crossArm, cy - crossArm * 0.45)
      ..lineTo(cx - crossArm * 0.45, cy - crossArm * 0.45)
      ..close();
    canvas.drawPath(crossPath, whiteFill);
    canvas.drawPath(crossPath, detailPaint);

    // Pare-chocs inférieur.
    final bumper = RRect.fromRectAndRadius(
      Rect.fromLTRB(sx(8), sy(63), sx(114), sy(69)),
      Radius.circular(sx(3)),
    );
    canvas.drawRRect(bumper, whiteFill);
    canvas.drawRRect(bumper, outlinePaint);

    // Roues arrière et avant.
    _drawWheel(canvas, Offset(sx(32), sy(70)), sx(11), outlinePaint, whiteFill, coralFill);
    _drawWheel(canvas, Offset(sx(88), sy(70)), sx(11), outlinePaint, whiteFill, coralFill);

    // Ligne de sol.
    if (showGroundLine) {
      canvas.drawLine(Offset(sx(10), sy(83)), Offset(sx(112), sy(83)), outlinePaint);
    }
  }

  void _drawWheel(
    Canvas canvas,
    Offset center,
    double radius,
    Paint outline,
    Paint whiteFill,
    Paint coralFill,
  ) {
    canvas.drawCircle(center, radius, whiteFill);
    canvas.drawCircle(center, radius, outline);

    // Rayons subtils animés lors du roulement.
    if (wheelAngle != 0) {
      final spokePaint = Paint()
        ..color = NajdBrandColors.charcoal.withValues(alpha: 0.45)
        ..strokeWidth = outline.strokeWidth * 0.55
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final angle = wheelAngle + (i * math.pi / 1.5);
        final p1 = Offset(center.dx + math.cos(angle) * radius * 0.85, center.dy + math.sin(angle) * radius * 0.85);
        final p2 = Offset(center.dx - math.cos(angle) * radius * 0.85, center.dy - math.sin(angle) * radius * 0.85);
        canvas.drawLine(p1, p2, spokePaint);
      }
    }

    canvas.drawCircle(center, radius * 0.45, coralFill);
    canvas.drawCircle(center, radius * 0.45, outline);
  }

  @override
  bool shouldRepaint(covariant NajdSideAmbulancePainter oldDelegate) =>
      oldDelegate.wheelAngle != wheelAngle ||
      oldDelegate.sirenGlow != sirenGlow ||
      oldDelegate.showGroundLine != showGroundLine;
}

/// Peintre vectoriel de l'ambulance 2D/isométrique vue de dessus (pour le Splash Screen).
class NajdTopDownAmbulancePainter extends CustomPainter {
  NajdTopDownAmbulancePainter({required this.sirenPhase});

  final double sirenPhase;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final strokeW = math.max(2.0, w * 0.04);

    // Ombre portée douce au sol (effet isométrique 2.5D).
    final shadowRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.08, w * 0.80, h * 0.88),
      Radius.circular(w * 0.18),
    );
    canvas.drawRRect(
      shadowRect,
      Paint()
        ..color = NajdBrandColors.charcoal.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Rétroviseurs latéraux.
    final mirrorPaint = Paint()..color = NajdBrandColors.charcoal;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.05, h * 0.27, w * 0.10, h * 0.06), Radius.circular(w * 0.03)),
      mirrorPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.85, h * 0.27, w * 0.10, h * 0.06), Radius.circular(w * 0.03)),
      mirrorPaint,
    );

    // Carrosserie blanche principale (orientée vers le haut).
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.12, h * 0.05, w * 0.76, h * 0.90),
      Radius.circular(w * 0.18),
    );
    canvas.drawRRect(bodyRect, Paint()..color = NajdBrandColors.white);

    // Bande corail sur les flancs et l'arrière.
    final coralBody = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.17, h * 0.36, w * 0.66, h * 0.54),
      Radius.circular(w * 0.10),
    );
    canvas.drawRRect(coralBody, Paint()..color = NajdBrandColors.coral);

    // Toit blanc centré à l'arrière.
    final roofPanel = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.23, h * 0.42, w * 0.54, h * 0.43),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(roofPanel, Paint()..color = NajdBrandColors.white);

    // Croix médicale corail sur le toit.
    final crossPaint = Paint()..color = NajdBrandColors.coral;
    final cx = w * 0.50;
    final cy = h * 0.65;
    final arm = w * 0.14;
    final thick = w * 0.075;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: arm * 2, height: thick),
        Radius.circular(w * 0.02),
      ),
      crossPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, cy), width: thick, height: arm * 2),
        Radius.circular(w * 0.02),
      ),
      crossPaint,
    );

    // Pare-brise panoramique avant.
    final windshield = Path()
      ..moveTo(w * 0.21, h * 0.28)
      ..quadraticBezierTo(w * 0.50, h * 0.18, w * 0.79, h * 0.28)
      ..lineTo(w * 0.74, h * 0.36)
      ..quadraticBezierTo(w * 0.50, h * 0.32, w * 0.26, h * 0.36)
      ..close();
    canvas.drawPath(windshield, Paint()..color = NajdBrandColors.charcoal);

    // Phares avant lumineux.
    final headlightPaint = Paint()..color = const Color(0xFFFFE082);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.20, h * 0.07, w * 0.15, h * 0.035), Radius.circular(w * 0.02)),
      headlightPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.65, h * 0.07, w * 0.15, h * 0.035), Radius.circular(w * 0.02)),
      headlightPaint,
    );

    // Contour net charbon du véhicule.
    canvas.drawRRect(
      bodyRect,
      Paint()
        ..color = NajdBrandColors.charcoal
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    // Gyrophare animé sur le toit avec halo pulsant.
    final pulse = (math.sin(sirenPhase * math.pi * 2) + 1) / 2;
    final haloPaint = Paint()
      ..color = NajdBrandColors.coral.withValues(alpha: 0.25 + 0.35 * pulse)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(Offset(w * 0.50, h * 0.40), w * (0.14 + 0.08 * pulse), haloPaint);

    final lightbar = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.50, h * 0.40), width: w * 0.32, height: h * 0.045),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(
      lightbar,
      Paint()..color = Color.lerp(NajdBrandColors.coral, const Color(0xFFFF8A65), pulse)!,
    );
    canvas.drawRRect(
      lightbar,
      Paint()
        ..color = NajdBrandColors.charcoal
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW * 0.7,
    );
  }

  @override
  bool shouldRepaint(covariant NajdTopDownAmbulancePainter oldDelegate) =>
      oldDelegate.sirenPhase != sirenPhase;
}
