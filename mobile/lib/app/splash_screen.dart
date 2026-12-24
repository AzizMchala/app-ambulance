import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/brand/najd_logo.dart';
import '../core/brand/najd_streets_backdrop.dart';
import '../core/errors/app_failure.dart';
import '../core/errors/failure_messages.dart';
import '../core/theme/widgets.dart';
import '../features/auth/presentation/session_controller.dart';
import '../l10n/app_localizations.dart';

/// Écran 1 : Splash Screen animé NAJD'ALERTE (équivalent 00:02 - 00:05).
///
/// Affiche un plan de rues minimaliste vu de dessus sur fond blanc, une ambulance
/// 2D/isométrique se déplaçant sur la voie centrale avec gyrophare pulsant, puis
/// révèle en fondu « NAJD'ALERTE » et « Your Emergency Partner » en bas de l'écran.
/// Les widgets clés sont reliés par [Hero] vers le header de l'écran de connexion.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _roadController;
  late final AnimationController _driveController;
  late final AnimationController _revealController;

  late final Animation<double> _brandOpacity;
  late final Animation<Offset> _brandSlide;
  late final Animation<double> _taglineOpacity;

  @override
  void initState() {
    super.initState();

    _roadController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    _driveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..forward();

    _revealController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _brandOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
    );
    _brandSlide = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _revealController,
        curve: const Interval(0.0, 0.78, curve: Cubic(0.22, 1, 0.36, 1)),
      ),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _revealController,
      curve: const Interval(0.32, 1.0, curve: Curves.easeOutCubic),
    );

    Future<void>.delayed(const Duration(milliseconds: 360), () {
      if (mounted) _revealController.forward();
    });
  }

  @override
  void dispose() {
    _roadController.dispose();
    _driveController.dispose();
    _revealController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l = AppLocalizations.of(context);
    final session = ref.watch(sessionControllerProvider);
    final error = session.hasError && !session.isLoading ? session.error : null;

    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Fond blanc/sombre avec rues/avenues stylisées en vue de dessus.
          AnimatedBuilder(
            animation: _roadController,
            builder: (context, _) {
              return CustomPaint(
                painter: NajdStreetsMapPainter(
                  scrollProgress: _roadController.value,
                  isDark: isDark,
                ),
              );
            },
          ),

          // Dégradé doux haut/bas pour la lisibilité du titre en bas.
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.25, 0.72, 1.0],
                  colors: [
                    c.canvas.withValues(alpha: 0.78),
                    c.canvas.withValues(alpha: 0.0),
                    c.canvas.withValues(alpha: 0.15),
                    c.canvas.withValues(alpha: 0.96),
                  ],
                ),
              ),
            ),
          ),

          // Contenu principal.
          SafeArea(
            child: error != null
                ? _buildErrorView(context, l, error)
                : Column(
                    children: [
                      const Spacer(flex: 3),
                      // Ambulance animée sur la route centrale avec Hero vers l'écran de connexion.
                      AnimatedBuilder(
                        animation: Listenable.merge([_roadController, _driveController]),
                        builder: (context, _) {
                          final drive = Curves.easeOutCubic.transform(_driveController.value);
                          final road = _roadController.value;
                          final yEntry = (1 - drive) * 140;
                          final laneSway = math.sin(drive * math.pi * 1.5) * 14 * (1 - drive * 0.4);
                          final steerAngle = math.cos(drive * math.pi * 1.5) * 0.08 * (1 - drive);
                          final pulse = (math.sin(road * math.pi * 4) + 1) / 2;

                          return Transform.translate(
                            offset: Offset(laneSway, yEntry),
                            child: Transform.rotate(
                              angle: steerAngle,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  // Halo radar d'urgence discret sous l'ambulance.
                                  Container(
                                    width: 112 + pulse * 24,
                                    height: 112 + pulse * 24,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: NajdBrandColors.coral.withValues(alpha: 0.08 * (1 - pulse * 0.5)),
                                      border: Border.all(
                                        color: NajdBrandColors.coral.withValues(alpha: 0.16 * (1 - pulse * 0.4)),
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                  Hero(
                                    tag: najdAmbulanceHeroTag,
                                    child: SizedBox(
                                      width: 68,
                                      height: 120,
                                      child: CustomPaint(
                                        painter: NajdTopDownAmbulancePainter(
                                          sirenPhase: (road * 2) % 1.0,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const Spacer(flex: 3),

                      // Nom et tagline en bas de l'écran en fondu (FadeIn) + Hero vers le header.
                      Padding(
                        padding: const EdgeInsets.only(bottom: 36, left: 24, right: 24),
                        child: Hero(
                          tag: najdBrandTitleHeroTag,
                          child: Material(
                            type: MaterialType.transparency,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FadeTransition(
                                  opacity: _brandOpacity,
                                  child: SlideTransition(
                                    position: _brandSlide,
                                    child: Text(
                                      "NAJD'ALERTE",
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontFamily: 'BricolageGrotesque',
                                        fontSize: 32,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.2,
                                        color: c.ink,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                FadeTransition(
                                  opacity: _taglineOpacity,
                                  child: Text(
                                    'Your Emergency Partner',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: 'InstrumentSans',
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.4,
                                      color: c.action,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView(BuildContext context, AppLocalizations l, Object error) {
    return Center(
      child: ContentFrame(
        child: AppCard(
          color: NajdBrandColors.cardSurface,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const NajdAlerteLogo(variant: NajdLogoVariant.stacked, markSize: 44),
              const SizedBox(height: AppSpace.x6),
              Text(
                failureMessage(l, error is AppFailure ? error : UnexpectedFailure(error)),
                style: context.text.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.x6),
              AppButton(
                label: l.commonRetry,
                onPressed: () => ref.invalidate(sessionControllerProvider),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
