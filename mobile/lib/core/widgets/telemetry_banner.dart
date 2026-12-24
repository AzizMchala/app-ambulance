import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../telemetry/telemetry_service.dart';

class TelemetryBanner extends ConsumerWidget {
  const TelemetryBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final telemetry = ref.watch(telemetryNotifierProvider);
    final notifier = ref.read(telemetryNotifierProvider.notifier);

    if (!telemetry.showBanner || telemetry.bannerMessage == null) {
      return const SizedBox.shrink();
    }

    final isOffline = !telemetry.isOnline;
    final backgroundColor = isOffline ? Colors.amber.shade900 : Colors.green.shade800;

    return Container(
      width: double.infinity,
      color: backgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Icon(
            isOffline ? Icons.wifi_off_rounded : Icons.sync_rounded,
            color: Colors.white,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              telemetry.bannerMessage!,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () => notifier.dismissBanner(),
            child: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}
