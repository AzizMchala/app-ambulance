import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/entities/hospital_statistics.dart';

class MonthlyAppointmentsChart extends StatefulWidget {
  const MonthlyAppointmentsChart({
    super.key,
    required this.breakdown,
    required this.selectedYear,
    required this.onYearChanged,
  });

  final List<MonthlyAppointmentCount> breakdown;
  final int selectedYear;
  final ValueChanged<int> onYearChanged;

  @override
  State<MonthlyAppointmentsChart> createState() => _MonthlyAppointmentsChartState();
}

class _MonthlyAppointmentsChartState extends State<MonthlyAppointmentsChart> {
  int? _hoveredMonth;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final maxCount = widget.breakdown.fold<int>(
      0,
      (max, m) => m.count > max ? m.count : max,
    );

    final years = [
      DateTime.now().year,
      DateTime.now().year - 1,
      DateTime.now().year - 2,
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Rendez-vous mensuels',
                  style: context.text.titleMedium,
                ),
              ),
              DropdownButton<int>(
                value: widget.selectedYear,
                underline: const SizedBox.shrink(),
                style: context.text.bodyMedium!.copyWith(
                  fontWeight: FontWeight.bold,
                  color: c.action,
                ),
                items: years.map((y) {
                  return DropdownMenuItem<int>(
                    value: y,
                    child: Text('$y'),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) widget.onYearChanged(val);
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x4),

          // Zone du graphique à 12 barres
          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: widget.breakdown.map((item) {
                final isHovered = _hoveredMonth == item.month;
                final heightFactor = maxCount > 0 ? (item.count / maxCount) : 0.0;
                final barHeight = (130 * heightFactor).clamp(6.0, 130.0);

                return Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() {
                        _hoveredMonth = _hoveredMonth == item.month ? null : item.month;
                      });
                    },
                    child: Tooltip(
                      message: '${item.monthFullName} ${widget.selectedYear} : ${item.count} rdv',
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (isHovered || item.count > 0)
                            Text(
                              '${item.count}',
                              style: context.text.labelSmall!.copyWith(
                                fontWeight: FontWeight.bold,
                                color: isHovered ? c.action : c.inkSoft,
                                fontSize: 10,
                              ),
                            )
                          else
                            const SizedBox(height: 14),
                          const SizedBox(height: 4),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            width: isHovered ? 16 : 12,
                            height: barHeight,
                            decoration: BoxDecoration(
                              color: item.count == 0
                                  ? c.surfaceSunken
                                  : isHovered
                                      ? c.action
                                      : c.action.withValues(alpha: 0.75),
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            item.monthShortName,
                            style: context.text.labelSmall!.copyWith(
                              fontSize: 9,
                              color: isHovered ? c.action : c.inkMuted,
                              fontWeight: isHovered ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
