import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/brand/najd_haptics.dart';
import '../../../core/brand/najd_logo.dart';
import '../../../core/brand/najd_transitions.dart';
import '../../../core/theme/widgets.dart';
import '../../triage/presentation/voice_triage_screen.dart';

/// Écran d'appel d'urgence rapide (mode Invité), accessible sans connexion
/// depuis l'écran de connexion via une transition [PageRouteBuilder].
class GuestEmergencyScreen extends StatefulWidget {
  const GuestEmergencyScreen({super.key});

  @override
  State<GuestEmergencyScreen> createState() => _GuestEmergencyScreenState();
}

class _GuestEmergencyScreenState extends State<GuestEmergencyScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _sosDispatched = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _callEmergency(String number, String label) async {
    final uri = Uri(scheme: 'tel', path: number);
    final launched = await launchUrl(uri);
    if (!launched && mounted) {
      AppFeedback.toast(context, 'Composez le $number ($label) depuis votre téléphone.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: c.canvas,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.headerGradient(brightness),
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 12,
              left: 16,
              right: 20,
              bottom: 24,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.arrow_back_rounded, color: c.ink),
                      tooltip: 'Retour',
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: NajdAlerteLogo(
                        variant: NajdLogoVariant.horizontal,
                        markSize: 32,
                        showTagline: false,
                      ),
                    ),
                    const ThemeToggleButton(onPeachHeader: true),
                  ],
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    "Appel d'urgence rapide",
                    style: TextStyle(
                      fontFamily: 'BricolageGrotesque',
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Mode Invité — Contactez immédiatement les secours sans compte.',
                    style: TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: c.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ContentFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Gros bouton micro : Triage Vocal IA en Temps Réel.
                    Material(
                      color: isDark ? c.surfaceSunken : NajdBrandColors.charcoal,
                      borderRadius: BorderRadius.circular(24),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () {
                          NajdHaptics.loginTap();
                          Navigator.of(context).push(
                            buildNajdFadeSlideRoute<void>(
                              builder: (_) => const VoiceTriageScreen(),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                          child: Row(
                            children: [
                              Container(
                                width: 52,
                                height: 52,
                                decoration: BoxDecoration(
                                  color: c.action,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.mic_rounded, color: Colors.white, size: 28),
                              ),
                              const SizedBox(width: 14),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Décrire l'urgence à la voix",
                                      style: TextStyle(
                                        fontFamily: 'BricolageGrotesque',
                                        fontSize: 17.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: 2),
                                    Text(
                                      'IA : analyse gravité, consigne & fiche SAMU en 1s',
                                      style: TextStyle(
                                        fontFamily: 'InstrumentSans',
                                        fontSize: 12.5,
                                        color: Color(0xFFD1D5DB),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Bouton SOS rapide animé.
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, child) {
                        final glow = 0.12 + (_pulseController.value * 0.14);
                        return Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: c.action.withValues(alpha: glow),
                                blurRadius: 24,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: child,
                        );
                      },
                      child: Material(
                        color: _sosDispatched ? c.success : c.action,
                        borderRadius: BorderRadius.circular(24),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () {
                            NajdHaptics.heartbeat();
                            setState(() => _sosDispatched = true);
                            _callEmergency('190', 'SAMU Urgences');
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                            child: Row(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _sosDispatched ? Icons.check_rounded : Icons.emergency_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _sosDispatched ? 'Alerte SOS déclenchée' : 'Appeler une ambulance (190)',
                                        style: const TextStyle(
                                          fontFamily: 'BricolageGrotesque',
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _sosDispatched
                                            ? 'Ligne directe vers le SAMU en cours...'
                                            : 'Priorité vitale • Réponse immédiate 24/7',
                                        style: TextStyle(
                                          fontFamily: 'InstrumentSans',
                                          fontSize: 13,
                                          color: Colors.white.withValues(alpha: 0.9),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.phone_forwarded_rounded, color: Colors.white),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const SectionLabel("Numéros d'urgence directs"),
                    _EmergencyTile(
                      number: '190',
                      title: 'SAMU — Urgences Médicales',
                      subtitle: 'Ambulance médicalisée et réanimation',
                      icon: Icons.local_hospital_rounded,
                      onTap: () => _callEmergency('190', 'SAMU'),
                    ),
                    const SizedBox(height: 12),
                    _EmergencyTile(
                      number: '198',
                      title: 'Protection Civile',
                      subtitle: 'Secours routier, incendie et évacuation',
                      icon: Icons.fire_truck_rounded,
                      onTap: () => _callEmergency('198', 'Protection Civile'),
                    ),
                    const SizedBox(height: 12),
                    _EmergencyTile(
                      number: '197',
                      title: 'Police Secours',
                      subtitle: 'Assistance sécurité et coordination',
                      icon: Icons.shield_rounded,
                      onTap: () => _callEmergency('197', 'Police'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmergencyTile extends StatelessWidget {
  const _EmergencyTile({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String number;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surfaceSunken,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: c.actionTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: c.action),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 13,
                        color: c.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.action.withValues(alpha: 0.35)),
                ),
                child: Text(
                  number,
                  style: TextStyle(
                    fontFamily: 'BricolageGrotesque',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: c.action,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
