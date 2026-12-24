import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../telemetry/barometer_service.dart';

class BarometerStatusBadge extends ConsumerWidget {
  const BarometerStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final barometerState = ref.watch(barometerNotifierProvider);
    final theme = Theme.of(context);

    final hasRisk = barometerState.medicalRiskAlert != null;
    final badgeColor = hasRisk ? Colors.orange.shade700 : theme.colorScheme.primary;

    return Tooltip(
      message: barometerState.medicalRiskAlert ??
          'Capteur Pression Barométrique Hardware: ${barometerState.formattedPressure} (${barometerState.formattedAltitude})',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: badgeColor.withAlpha(30),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: badgeColor.withAlpha(100), width: 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasRisk ? Icons.warning_amber_rounded : Icons.compress_rounded,
              size: 16,
              color: badgeColor,
            ),
            const SizedBox(width: 5),
            Text(
              barometerState.formattedPressure,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: badgeColor,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '(${barometerState.formattedAltitude})',
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 10,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
