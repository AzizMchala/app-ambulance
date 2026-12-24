import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/widgets.dart';
import '../../data/proximity_sensor_service.dart';
import '../controllers/privacy_shield_controller.dart';

/// Enveloppe qui floute et masque automatiquement un widget médical sensible
/// lorsque le capteur de proximité ou d'inclinaison détecte un besoin de confidentialité.
class PrivacyShieldWrapper extends ConsumerWidget {
  const PrivacyShieldWrapper({
    super.key,
    required this.child,
    this.borderRadius = AppRadius.xl,
    this.compact = false,
  });

  final Widget child;
  final double borderRadius;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final masked = ref.watch(isPrivacyShieldMaskedProvider);
    final simulated = ref.watch(simulatedProximityProvider);

    ref.listen<bool>(isPrivacyShieldMaskedProvider, (prev, next) {
      if (prev != next && next) {
        HapticFeedback.selectionClick();
      }
    });

    final reasonText = simulated
        ? 'Mode simulation activé'
        : 'Éloignez votre main du capteur de proximité pour afficher le dossier';

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        children: [
          child,
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !masked,
              child: AnimatedOpacity(
                opacity: masked ? 1 : 0,
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOutCubic,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: masked ? 10 : 0, sigmaY: masked ? 10 : 0),
                  child: Container(
                    color: c.ink.withValues(alpha: 0.68),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(AppSpace.x5),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: compact ? 44 : 54,
                          height: compact ? 44 : 54,
                          decoration: BoxDecoration(
                            color: c.action,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: c.action.withValues(alpha: 0.35),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.visibility_off_rounded,
                            color: Colors.white,
                            size: compact ? 22 : 26,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Bouclier de confidentialité actif',
                          textAlign: TextAlign.center,
                          style: (compact ? context.text.titleSmall : context.text.titleLarge)!.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          reasonText,
                          textAlign: TextAlign.center,
                          style: context.text.bodySmall!.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                        if (simulated) ...[
                          const SizedBox(height: 12),
                          TextButton.icon(
                            onPressed: () => ref.read(simulatedProximityProvider.notifier).setNear(false),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white.withValues(alpha: 0.16),
                            ),
                            icon: const Icon(Icons.visibility_rounded, size: 16),
                            label: const Text('Révéler (fin simulation)'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte de contrôle des capteurs de confidentialité (Proximité + Inclinaison/Retournement).
class PrivacyShieldControlCard extends ConsumerWidget {
  const PrivacyShieldControlCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final enabled = ref.watch(privacyShieldEnabledProvider);
    final masked = ref.watch(isPrivacyShieldMaskedProvider);
    final reading = ref.watch(privacySensorReadingProvider).value;
    final simulated = ref.watch(simulatedProximityProvider);
    final availableAsync = ref.watch(proximitySensorAvailableProvider);
    final summaryAsync = ref.watch(privacySensorSummaryProvider);
    final hardwareAvailable = availableAsync.value ?? false;
    final hardwareNames = (reading?.sensorSummary.isNotEmpty == true)
        ? reading!.sensorSummary
        : (summaryAsync.value ?? '');

    final (pillLabel, pillTone) = !enabled
        ? ('Désactivé', StatusTone.neutral)
        : masked
        ? ('Objet proche • Masqué', StatusTone.warning)
        : ('Capteur actif • Protégé', StatusTone.success);

    return AppCard(
      color: c.surfaceSunken,
      borderSide: BorderSide(color: c.line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(
                icon: Icons.sensors_rounded,
                background: enabled ? c.actionTint : c.neutralTint,
                foreground: enabled ? c.action : c.inkMuted,
                size: 42,
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bouclier de confidentialité',
                      style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hardwareAvailable
                          ? (hardwareNames.isNotEmpty
                              ? 'Actif : $hardwareNames'
                              : 'Capteurs de proximité et inclinaison actifs')
                          : 'Capteur matériel prêt sur smartphone Android/iOS',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              Switch(
                value: enabled,
                activeThumbColor: c.action,
                activeTrackColor: c.action.withValues(alpha: 0.35),
                onChanged: (v) {
                  if (!v) {
                    ref.read(simulatedProximityProvider.notifier).setNear(false);
                  }
                  ref.read(privacyShieldEnabledProvider.notifier).setEnabled(v);
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          Text(
            'Couvrez le capteur de proximité en haut du téléphone avec votre main pour flouter instantanément votre carte médicale.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: AppSpace.x3),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
              StatusPill(label: pillLabel, tone: pillTone),
              if (enabled)
                TextButton.icon(
                  onPressed: () => ref.read(simulatedProximityProvider.notifier).toggle(),
                  style: TextButton.styleFrom(
                    foregroundColor: c.action,
                    backgroundColor: c.actionTint,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    simulated ? Icons.visibility_rounded : Icons.pan_tool_alt_outlined,
                    size: 16,
                  ),
                  label: Text(
                    simulated ? 'Désactiver simulation' : 'Tester le floutage',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
