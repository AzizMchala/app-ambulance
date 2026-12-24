import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';

/// Écran réservé (vide) pour les modules des collègues dans la barre Client
/// (E2 SOS et historique, E4 Rendez-vous, E5 Rappels de médicaments).
class ColleagueModulePlaceholderTab extends StatelessWidget {
  const ColleagueModulePlaceholderTab({
    super.key,
    required this.moduleCode,
    required this.title,
    required this.subtitle,
    required this.sensorLabel,
    required this.icon,
    this.plannedFeatures = const [],
  });

  final String moduleCode;
  final String title;
  final String subtitle;
  final String sensorLabel;
  final IconData icon;
  final List<String> plannedFeatures;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppColors.headerGradient(brightness),
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(color: c.action, shape: BoxShape.circle),
                      child: Icon(icon, color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          StatusPill(label: '$moduleCode — À intégrer', tone: StatusTone.info),
                          const SizedBox(height: 8),
                          Text(title, style: context.text.titleLarge!.copyWith(color: c.ink)),
                          const SizedBox(height: 4),
                          Text(subtitle, style: context.text.bodySmall!.copyWith(color: c.inkSoft)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.x4),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.sensors_rounded, size: 20, color: c.action),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Capteur prévu : $sensorLabel',
                            style: context.text.titleSmall!.copyWith(color: c.ink),
                          ),
                        ),
                      ],
                    ),
                    if (plannedFeatures.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.x3),
                      const Divider(),
                      const SizedBox(height: AppSpace.x2),
                      for (final item in plannedFeatures)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.circle, size: 7, color: c.action),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(item, style: context.text.bodySmall!.copyWith(color: c.inkSoft)),
                              ),
                            ],
                          ),
                        ),
                    ],
                    const SizedBox(height: AppSpace.x2),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.surfaceSunken,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.construction_rounded, size: 18, color: c.inkMuted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Emplacement vide réservé : ce module sera développé et intégré par votre collègue.',
                              style: context.text.bodySmall!.copyWith(color: c.inkMuted),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
