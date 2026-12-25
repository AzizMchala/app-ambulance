import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/services/light_sensor_service.dart';
import '../providers/light_sensor_provider.dart';

/// Composant affichant l'état du capteur de luminosité et le mode d'adaptation visuelle.
class AmbientLightBadge extends ConsumerWidget {
  const AmbientLightBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lightAsync = ref.watch(lightSensorStateProvider);
    final c = context.colors;

    final state = lightAsync.asData?.value ?? const LightSensorState.fallback();

    final (label, icon, bg, fg) = switch (state.level) {
      LightLevel.high => (
          'Luminosité élevée (${state.lux} lx) — Mode haute lisibilité actif',
          Icons.wb_sunny_rounded,
          c.actionTint,
          c.onActionTint,
        ),
      LightLevel.low => (
          'Faible luminosité (${state.lux} lx) — Mode confort visuel',
          Icons.nightlight_round,
          c.surfaceSunken,
          c.inkSoft,
        ),
      LightLevel.normal => (
          state.isAvailable
              ? 'Luminosité ambiante (${state.lux} lx) — Normale'
              : 'Capteur de luminosité non disponible (Mode standard)',
          Icons.light_mode_outlined,
          c.surfaceSunken,
          c.inkMuted,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.x3, vertical: AppSpace.x2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: AppSpace.x2),
          Expanded(
            child: Text(
              label,
              style: context.text.labelSmall!.copyWith(
                color: fg,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
