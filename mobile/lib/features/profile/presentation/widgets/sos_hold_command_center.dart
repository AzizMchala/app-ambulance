import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/brand/najd_logo.dart';
import '../../../../core/brand/najd_transitions.dart';
import '../../../../core/theme/widgets.dart';
import '../../../triage/presentation/voice_triage_screen.dart';
import '../../domain/patient_profile.dart';

/// Lanceur URI injectable pour tester les appels/SMS en tests widget.
final emergencyUriLauncherProvider = Provider<Future<bool> Function(Uri uri)>(
  (_) => (uri) => launchUrl(uri),
);

/// Génère le texte SMS pré-rempli à partir du Passeport Médical (Module E1).
String buildEmergencySmsBody(PatientProfile profile) {
  final lines = <String>[
    "ALERTE SOS NAJD'ALERTE — URGENCE VITALE",
    'Patient : ${profile.fullName}',
    if (profile.phone != null && profile.phone!.trim().isNotEmpty)
      'Téléphone : ${profile.phone!.trim()}',
    'Groupe sanguin : ${profile.bloodType?.label ?? "Non renseigné"}',
    'Allergies : ${profile.hasAllergies ? profile.allergies!.trim() : "Aucune connue"}',
    if (profile.medicalNotes != null && profile.medicalNotes!.trim().isNotEmpty)
      'Notes médicales : ${profile.medicalNotes!.trim()}',
    if (profile.address != null && profile.address!.trim().isNotEmpty)
      'Adresse : ${profile.address!.trim()}${profile.city != null && profile.city!.trim().isNotEmpty ? ", ${profile.city!.trim()}" : ""}'
    else if (profile.city != null && profile.city!.trim().isNotEmpty)
      'Ville : ${profile.city!.trim()}',
    'Merci de me joindre ou d’appeler le 190 (SAMU) immédiatement.',
  ];
  return lines.join('\n');
}

/// Construit l'URI `sms:` pré-remplie vers [primaryContact] (ou destinataire libre si absent).
Uri buildEmergencySmsUri({
  required PatientProfile profile,
  EmergencyContact? primaryContact,
}) {
  final cleanPhone = primaryContact?.phone.replaceAll(RegExp(r'\s+'), '') ?? '';
  final body = buildEmergencySmsBody(profile);
  return Uri(
    scheme: 'sms',
    path: cleanPhone,
    queryParameters: {'body': body},
  );
}

/// Centre de commande SOS avec maintien 5 secondes, vibration puissante et SMS pré-rempli.
class SosHoldCommandCenter extends ConsumerStatefulWidget {
  const SosHoldCommandCenter({
    super.key,
    required this.profile,
    required this.primaryContact,
    required this.onAddPrimaryContact,
    this.holdDuration = const Duration(seconds: 5),
    this.onTriggered,
    this.alertSheetHeader,
  });

  final PatientProfile profile;
  final EmergencyContact? primaryContact;
  final VoidCallback onAddPrimaryContact;
  final Duration holdDuration;

  /// Appelé une fois les 5 secondes atteintes, en plus du SMS et de la fiche d'alerte (module E2).
  final VoidCallback? onTriggered;

  /// Élément facultatif affiché sous le titre de la fiche d'alerte (module E2).
  final Widget? alertSheetHeader;

  @override
  ConsumerState<SosHoldCommandCenter> createState() => _SosHoldCommandCenterState();
}

class _SosHoldCommandCenterState extends ConsumerState<SosHoldCommandCenter>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AnimationController _holdController;

  int? _activePointerId;
  Offset? _pointerStart;
  bool _holding = false;
  bool _cancelledEarly = false;
  bool _triggeredForPress = false;
  int _lastTickSecond = -1;

  int _entranceSweeps = 0;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          if (_holding || _entranceSweeps < 2) {
            _entranceSweeps++;
            _pulseController.forward(from: 0);
          }
        }
      })
      ..forward();

    _holdController = AnimationController(
      vsync: this,
      duration: widget.holdDuration,
    )
      ..addListener(_onHoldTick)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_triggeredForPress) {
          _triggeredForPress = true;
          _onSosThresholdReached();
        }
      });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _holdController.dispose();
    super.dispose();
  }

  void _onHoldTick() {
    if (!_holding || !mounted) return;
    final totalSecs = widget.holdDuration.inSeconds;
    final elapsedSecs = (_holdController.value * totalSecs).floor();
    if (elapsedSecs > _lastTickSecond && elapsedSecs < totalSecs) {
      _lastTickSecond = elapsedSecs;
      unawaited(NajdHaptics.sosTick());
    }
    setState(() {});
  }

  void _startHold(PointerDownEvent event) {
    if (_activePointerId != null) return;
    setState(() {
      _activePointerId = event.pointer;
      _pointerStart = event.position;
      _holding = true;
      _cancelledEarly = false;
      _triggeredForPress = false;
      _lastTickSecond = 0;
    });
    unawaited(NajdHaptics.sosTick());
    if (!_pulseController.isAnimating) {
      _pulseController.forward(from: 0);
    }
    _holdController.forward(from: 0);
  }

  void _endHold({required bool canceled}) {
    if (!_holding) return;
    final completed = _triggeredForPress || _holdController.status == AnimationStatus.completed;
    _holdController.stop();
    if (!completed) {
      _holdController.reset();
    }
    setState(() {
      _activePointerId = null;
      _pointerStart = null;
      _holding = false;
      if (!completed && !canceled) {
        _cancelledEarly = true;
      }
    });
  }

  Future<void> _onSosThresholdReached() async {
    unawaited(NajdHaptics.sosTriggered());
    widget.onTriggered?.call();
    setState(() {
      _holding = false;
      _cancelledEarly = false;
      _activePointerId = null;
      _pointerStart = null;
    });
    _holdController.reset();

    if (!mounted) return;
    final launcher = ref.read(emergencyUriLauncherProvider);
    final contact = widget.primaryContact;

    // Ouvre immédiatement la fiche d'alerte SOS active, et prépare le SMS si un contact E1 est défini.
    if (contact != null) {
      final smsUri = buildEmergencySmsUri(profile: widget.profile, primaryContact: contact);
      unawaited(launcher(smsUri));
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => _ActiveSosAlertSheet(
        header: widget.alertSheetHeader,
        profile: widget.profile,
        primaryContact: contact,
        onSendSms: () => _openEmergencySms(),
        onCallNumber: (phone, label) => _callNumber(phone, label),
        onOpenVoiceTriage: () {
          Navigator.of(sheetCtx).pop();
          Navigator.of(context).push(
            buildNajdFadeSlideRoute<void>(builder: (_) => const VoiceTriageScreen()),
          );
        },
        onAddContact: () {
          Navigator.of(sheetCtx).pop();
          widget.onAddPrimaryContact();
        },
      ),
    );
  }

  Future<void> _openEmergencySms() async {
    final launcher = ref.read(emergencyUriLauncherProvider);
    final uri = buildEmergencySmsUri(
      profile: widget.profile,
      primaryContact: widget.primaryContact,
    );
    final ok = await launcher(uri);
    if (!ok && mounted) {
      AppFeedback.toast(context, 'Ouvrez Messages pour envoyer le SMS SOS pré-rempli.', error: true);
    }
  }

  Future<void> _callNumber(String phone, String label) async {
    await NajdHaptics.loginTap();
    final launcher = ref.read(emergencyUriLauncherProvider);
    final clean = phone.replaceAll(RegExp(r'\s+'), '');
    final ok = await launcher(Uri(scheme: 'tel', path: clean));
    if (!ok && mounted) {
      AppFeedback.toast(context, 'Composez le $phone ($label) sur votre téléphone.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final contact = widget.primaryContact;

    final totalMs = widget.holdDuration.inMilliseconds;
    final remainingSeconds = math.max(
      1,
      ((1.0 - _holdController.value) * totalMs / 1000).ceil(),
    );

    final stageBg = isDark ? const Color(0xFF141B24) : NajdBrandColors.white;
    final stageBorder = isDark
        ? NajdBrandColors.coral.withValues(alpha: 0.28)
        : NajdBrandColors.coral.withValues(alpha: 0.22);

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: stageBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: stageBorder, width: 1.3),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? [const Color(0xFF1B2330), const Color(0xFF111720)]
              : [const Color(0xFFFFF6F4), NajdBrandColors.white],
        ),
        boxShadow: [
          BoxShadow(
            color: NajdBrandColors.coral.withValues(alpha: isDark ? 0.14 : 0.10),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Barre de statut supérieure
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.actionTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: NajdBrandColors.coral.withValues(alpha: 0.25)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: NajdBrandColors.coral,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Balise SOS Active',
                      style: TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: c.action,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: contact == null ? widget.onAddPrimaryContact : _openEmergencySms,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: contact != null ? c.successTint : c.warningTint,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        contact != null ? Icons.verified_user_rounded : Icons.person_add_alt_1_rounded,
                        size: 14,
                        color: contact != null ? c.success : c.warning,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        contact != null ? 'SMS E1 : ${contact.fullName.split(" ").first}' : 'Définir contact E1',
                        style: TextStyle(
                          fontFamily: 'InstrumentSans',
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: contact != null ? c.success : c.warning,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Bannière si relâché avant 5s
          if (_cancelledEarly) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1F2937) : c.surfaceSunken,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: c.line),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: c.actionTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.shield_outlined, size: 18, color: c.action),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Alerte Annulée',
                          style: context.text.titleSmall!.copyWith(
                            color: c.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Maintenez le bouton plus de 5 secondes pour déclencher le SOS.',
                          style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => setState(() => _cancelledEarly = false),
                    icon: Icon(Icons.close_rounded, size: 18, color: c.inkMuted),
                    tooltip: 'Fermer',
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          // Grand bouton radar circulaire SOS (Maintenir 5s)
          Center(
            child: Listener(
              key: const ValueKey('sos-hold-button'),
              behavior: HitTestBehavior.opaque,
              onPointerDown: _startHold,
              onPointerMove: (event) {
                if (!_holding || event.pointer != _activePointerId || _pointerStart == null) {
                  return;
                }
                if ((event.position - _pointerStart!).distance > 22) {
                  _endHold(canceled: true);
                }
              },
              onPointerUp: (event) {
                if (event.pointer == _activePointerId) {
                  _endHold(canceled: false);
                }
              },
              onPointerCancel: (event) {
                if (event.pointer == _activePointerId) {
                  _endHold(canceled: true);
                }
              },
              child: Semantics(
                button: true,
                label: 'Bouton SOS maintenir 5 secondes',
                child: SizedBox(
                  width: 214,
                  height: 214,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_pulseController, _holdController]),
                    builder: (context, _) {
                      final pulse = _pulseController.value;
                      final progress = _holdController.value;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          // Anneaux radar animés
                          for (var i = 0; i < 2; i++)
                            _RadarRing(
                              progress: (pulse + i * 0.5) % 1.0,
                              maxRadius: _holding ? 212 : 204,
                              color: NajdBrandColors.coral,
                              active: _holding,
                            ),
                          // Cercle de progression 5 secondes
                          CustomPaint(
                            size: const Size(178, 178),
                            painter: _HoldProgressRingPainter(
                              progress: progress,
                              trackColor: NajdBrandColors.coral.withValues(alpha: isDark ? 0.22 : 0.16),
                              progressColor: NajdBrandColors.coral,
                            ),
                          ),
                          // Cœur du bouton aux couleurs exactes du logo NAJD'ALERTE (#EF533B + #222222)
                          AnimatedScale(
                            scale: _holding ? 0.94 : 1.0,
                            duration: const Duration(milliseconds: 140),
                            curve: Curves.easeOutCubic,
                            child: Container(
                              width: 152,
                              height: 152,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const RadialGradient(
                                  center: Alignment(-0.25, -0.3),
                                  radius: 1.05,
                                  colors: [
                                    Color(0xFFFF7A64),
                                    NajdBrandColors.coral,
                                    Color(0xFFD63B23),
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: NajdBrandColors.coral.withValues(alpha: _holding ? 0.55 : 0.36),
                                    blurRadius: _holding ? 34 : 24,
                                    spreadRadius: _holding ? 4 : 1,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    _holding ? 'MAINTENEZ...' : 'DÉTRESSE',
                                    style: TextStyle(
                                      fontFamily: 'InstrumentSans',
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.4,
                                      color: Colors.white.withValues(alpha: 0.92),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _holding ? '$remainingSeconds s' : 'SOS',
                                    style: const TextStyle(
                                      fontFamily: 'BricolageGrotesque',
                                      fontSize: 38,
                                      height: 1.05,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: NajdBrandColors.charcoal.withValues(alpha: 0.88),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.white.withValues(alpha: 0.18),
                                      ),
                                    ),
                                    child: Text(
                                      _holding ? 'RELÂCHER = ANNULER' : 'MAINTENIR 5S',
                                      style: const TextStyle(
                                        fontFamily: 'InstrumentSans',
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.7,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.bolt_rounded, size: 16, color: NajdBrandColors.coral),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'Alerte SMS Contact E1, Passeport Médical & SAMU 190',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall!.copyWith(
                    color: c.inkSoft,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          Divider(color: c.line),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Text(
                  'APPEL DIRECT RAPIDE',
                  style: context.text.labelSmall!.copyWith(
                    color: c.inkMuted,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 7, color: c.success),
                  const SizedBox(width: 5),
                  Text(
                    'Secours prêts',
                    style: context.text.bodySmall!.copyWith(
                      color: c.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _QuickEmergencyTile(
                  icon: Icons.medical_services_rounded,
                  title: 'SAMU',
                  code: '190',
                  accent: NajdBrandColors.coral,
                  onTap: () => _callNumber('190', 'SAMU'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickEmergencyTile(
                  icon: Icons.local_fire_department_rounded,
                  title: 'Pompiers',
                  code: '198',
                  accent: c.warning,
                  onTap: () => _callNumber('198', 'Protection Civile'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickEmergencyTile(
                  icon: Icons.local_police_rounded,
                  title: 'Police',
                  code: '197',
                  accent: c.ink,
                  onTap: () => _callNumber('197', 'Police'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _QuickEmergencyTile(
                  icon: contact != null ? Icons.sms_rounded : Icons.person_add_alt_1_rounded,
                  title: 'SMS E1',
                  code: contact != null ? contact.fullName.split(' ').first : 'Ajouter',
                  accent: c.success,
                  onTap: contact != null ? _openEmergencySms : widget.onAddPrimaryContact,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RadarRing extends StatelessWidget {
  const _RadarRing({
    required this.progress,
    required this.maxRadius,
    required this.color,
    required this.active,
  });

  final double progress;
  final double maxRadius;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final size = 152 + (maxRadius - 152) * progress;
    final alpha = ((1.0 - progress) * (active ? 0.36 : 0.18)).clamp(0.0, 1.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: color.withValues(alpha: alpha),
          width: active ? 2.2 : 1.3,
        ),
      ),
    );
  }
}

class _HoldProgressRingPainter extends CustomPainter {
  const _HoldProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4;
    const strokeWidth = 6.5;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    final activePaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HoldProgressRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}

class _QuickEmergencyTile extends StatelessWidget {
  const _QuickEmergencyTile({
    required this.icon,
    required this.title,
    required this.code,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String code;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surfaceSunken,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.line),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'InstrumentSans',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'BricolageGrotesque',
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActiveSosAlertSheet extends StatelessWidget {
  const _ActiveSosAlertSheet({
    this.header,
    required this.profile,
    required this.primaryContact,
    required this.onSendSms,
    required this.onCallNumber,
    required this.onOpenVoiceTriage,
    required this.onAddContact,
  });

  final Widget? header;
  final PatientProfile profile;
  final EmergencyContact? primaryContact;
  final VoidCallback onSendSms;
  final void Function(String phone, String label) onCallNumber;
  final VoidCallback onOpenVoiceTriage;
  final VoidCallback onAddContact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.paddingOf(context).bottom + 22,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: c.line,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.actionTint,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: NajdBrandColors.coral.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: const BoxDecoration(
                      color: NajdBrandColors.coral,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.emergency_share_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ALERTE SOS DÉCLENCHÉE',
                          style: context.text.titleMedium!.copyWith(
                            color: NajdBrandColors.coral,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Fiche vitale prête • Contact d’urgence & SAMU 190',
                          style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (header != null) ...[header!, const SizedBox(height: 14)],

            // Passeport médical visible pour les secours
            AppCard(
              color: c.surfaceSunken,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          profile.fullName,
                          style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      StatusPill(
                        label: profile.bloodType?.label ?? 'Groupe inconnu',
                        tone: StatusTone.info,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Allergies : ${profile.hasAllergies ? profile.allergies! : "Aucune allergie renseignée"}',
                    style: context.text.bodySmall!.copyWith(
                      color: profile.hasAllergies ? c.danger : c.inkSoft,
                      fontWeight: profile.hasAllergies ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  if (profile.medicalNotes != null && profile.medicalNotes!.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Notes : ${profile.medicalNotes!}',
                      style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (primaryContact != null) ...[
              AppButton(
                label: 'Envoyer SMS SOS à ${primaryContact!.fullName}',
                icon: Icons.sms_rounded,
                onPressed: onSendSms,
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Appeler ${primaryContact!.fullName} (${primaryContact!.phone})',
                icon: Icons.call_rounded,
                variant: AppButtonVariant.secondary,
                onPressed: () => onCallNumber(primaryContact!.phone, primaryContact!.fullName),
              ),
            ] else ...[
              InlineNotice(
                tone: NoticeTone.warning,
                message: 'Aucun contact principal défini. Le SMS peut être envoyé à un destinataire libre.',
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Préparer le SMS SOS',
                icon: Icons.sms_rounded,
                onPressed: onSendSms,
              ),
              const SizedBox(height: 8),
              AppButton(
                label: 'Ajouter un contact principal (E1)',
                icon: Icons.person_add_alt_1_rounded,
                variant: AppButtonVariant.secondary,
                onPressed: onAddContact,
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Appeler 190',
                    icon: Icons.local_hospital_rounded,
                    variant: AppButtonVariant.danger,
                    onPressed: () => onCallNumber('190', 'SAMU'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: 'Triage Vocal IA',
                    icon: Icons.mic_rounded,
                    variant: AppButtonVariant.secondary,
                    onPressed: onOpenVoiceTriage,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
