import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../telemetry/telemetry_service.dart';

class TelemetryStatusBadge extends ConsumerWidget {
  const TelemetryStatusBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final telemetry = ref.watch(telemetryNotifierProvider);
    final notifier = ref.read(telemetryNotifierProvider.notifier);

    Color badgeColor;
    IconData signalIcon;

    switch (telemetry.signalQuality) {
      case SignalQuality.excellent:
        badgeColor = Colors.green.shade700;
        signalIcon = Icons.signal_cellular_4_bar_rounded;
        break;
      case SignalQuality.good:
        badgeColor = Colors.teal.shade700;
        signalIcon = Icons.signal_cellular_alt_rounded;
        break;
      case SignalQuality.weak:
        badgeColor = Colors.orange.shade800;
        signalIcon = Icons.signal_cellular_alt_2_bar_rounded;
        break;
      case SignalQuality.deadZone:
        badgeColor = Colors.red.shade800;
        signalIcon = Icons.signal_cellular_off_rounded;
        break;
    }

    return Tooltip(
      message: 'Télémetrie Réseau (Toucher pour tester Zone Blanche)',
      child: InkWell(
        onTap: () => notifier.toggleDeadZoneSimulation(),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (telemetry.isAutoSaving)
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(signalIcon, size: 16, color: badgeColor),
              const SizedBox(width: 4),
              Text(
                '${telemetry.networkType} (${telemetry.signalDbm} dBm)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: badgeColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
