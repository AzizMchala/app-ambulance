import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/entities/hospital_statistics.dart';

class StatusBreakdownCard extends StatelessWidget {
  const StatusBreakdownCard({
    super.key,
    required this.stats,
  });

  final HospitalStatistics stats;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Statistiques complémentaires',
            style: context.text.titleMedium,
          ),
          const SizedBox(height: AppSpace.x4),

          Row(
            children: [
              Expanded(
                child: _InfoTile(
                  title: 'Mois le plus chargé',
                  value: stats.peakMonthName,
                  icon: Icons.trending_up_rounded,
                  color: c.action,
                ),
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: _InfoTile(
                  title: 'Moyenne mensuelle',
                  value: '${stats.monthlyAverage} rdv',
                  icon: Icons.functions_rounded,
                  color: c.inkSoft,
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpace.x6),
          Text(
            'Répartition par statut',
            style: context.text.labelSmall!.copyWith(
              color: c.inkMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpace.x3),

          _ProgressBar(
            label: 'Confirmés',
            percentage: stats.confirmedPercentage,
            count: stats.confirmedAppointments,
            color: c.success,
          ),
          const SizedBox(height: AppSpace.x3),

          _ProgressBar(
            label: 'En attente',
            percentage: stats.pendingPercentage,
            count: stats.pendingAppointments,
            color: c.warning,
          ),
          const SizedBox(height: AppSpace.x3),

          _ProgressBar(
            label: 'Annulés',
            percentage: stats.cancelledPercentage,
            count: stats.cancelledAppointments,
            color: c.danger,
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.x3),
      decoration: BoxDecoration(
        color: context.colors.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: AppSpace.x2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: context.text.labelSmall!.copyWith(fontSize: 10),
                ),
                Text(
                  value,
                  style: context.text.titleSmall!.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.label,
    required this.percentage,
    required this.count,
    required this.color,
  });

  final String label;
  final double percentage;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: context.text.bodySmall),
            Text(
              '$count (${percentage.toStringAsFixed(1)}%)',
              style: context.text.bodySmall!.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percentage / 100.0,
            backgroundColor: context.colors.surfaceSunken,
            valueColor: AlwaysStoppedAnimation<Color>(color),
            minHeight: 8,
          ),
        ),
      ],
    );
  }
}
