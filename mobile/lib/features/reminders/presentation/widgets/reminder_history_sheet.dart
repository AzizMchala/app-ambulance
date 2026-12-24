import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/medication_reminder.dart';

/// Liste des prises confirmées, la plus récente en premier.
class ReminderHistorySheet extends StatelessWidget {
  const ReminderHistorySheet({super.key, required this.reminder});

  final MedicationReminder reminder;

  static Future<void> show(BuildContext context, MedicationReminder reminder) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ReminderHistorySheet(reminder: reminder),
  );

  @override
  Widget build(BuildContext context) {
    final entries = reminder.takenHistory.reversed.toList();
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.x2, AppSpace.gutter, AppSpace.x6),
        children: [
          Text('Prises de ${reminder.medicationName}', style: context.text.headlineSmall),
          const SizedBox(height: AppSpace.x4),
          if (entries.isEmpty) Text('Aucune prise confirmée.', style: context.text.bodyMedium),
          for (final entry in entries)
            InfoRow(label: Formatters.date(entry.takenAt), value: Formatters.time(entry.takenAt)),
        ],
      ),
    );
  }
}
