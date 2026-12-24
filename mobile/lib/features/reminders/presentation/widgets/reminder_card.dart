import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/medication_reminder.dart';
import 'reminder_format.dart';

enum ReminderMenuAction { edit, extend, history, delete }

class ReminderCard extends StatelessWidget {
  const ReminderCard({
    super.key,
    required this.reminder,
    required this.now,
    required this.busy,
    required this.onConfirm,
    required this.onSnooze,
    required this.onExtend,
    required this.onActiveChanged,
    required this.onMenu,
  });

  final MedicationReminder reminder;
  final DateTime now;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onSnooze;
  final VoidCallback onExtend;
  final ValueChanged<bool> onActiveChanged;
  final ValueChanged<ReminderMenuAction> onMenu;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final r = reminder;
    final status = r.statusAt(now);
    final next = r.nextOccurrence(now);

    final (label, tone) = switch (status) {
      DoseStatus.due => ('À prendre', StatusTone.danger),
      DoseStatus.snoozed => ('Reporté à ${Formatters.time(r.snoozedUntil!)}', StatusTone.warning),
      DoseStatus.taken => ('Pris', StatusTone.success),
      DoseStatus.paused => ('En pause', StatusTone.neutral),
      DoseStatus.finished => ('Terminé', StatusTone.neutral),
      DoseStatus.upcoming => (next == null ? 'À venir' : 'Prévu ${dayAndTime(next, now)}', StatusTone.neutral),
    };
    final needsAction = status == DoseStatus.due || status == DoseStatus.snoozed;
    final canConfirm = needsAction || status == DoseStatus.upcoming;

    return AppCard(
      color: c.surfaceSunken,
      borderSide: BorderSide(color: status == DoseStatus.due ? c.action : c.line),
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.scheduleTime, style: context.text.headlineMedium!.copyWith(color: c.action)),
                    Text(r.medicationName, style: context.text.titleLarge),
                    Text(
                      '${r.dosage} • ${frequencyLabel(r)}',
                      style: context.text.bodyMedium!.copyWith(color: c.inkSoft),
                    ),
                    if (r.instructions != null) Text(r.instructions!, style: context.text.bodySmall),
                  ],
                ),
              ),
              if (status != DoseStatus.finished)
                Switch.adaptive(value: r.isActive, onChanged: busy ? null : onActiveChanged),
              PopupMenuButton<ReminderMenuAction>(
                tooltip: 'Options de ${r.medicationName}',
                enabled: !busy,
                icon: Icon(Icons.more_vert_rounded, color: c.inkSoft),
                onSelected: onMenu,
                itemBuilder: (_) => [
                  PopupMenuItem(value: ReminderMenuAction.edit, child: Text(l.commonEdit)),
                  if (r.isLimited)
                    const PopupMenuItem(value: ReminderMenuAction.extend, child: Text('Prolonger le traitement')),
                  const PopupMenuItem(value: ReminderMenuAction.history, child: Text('Historique des prises')),
                  PopupMenuItem(value: ReminderMenuAction.delete, child: Text(l.commonDelete)),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusPill(label: label, tone: tone),
          ),
          if (r.isLimited) ...[
            const SizedBox(height: AppSpace.x3),
            Text(treatmentLabel(r, now), style: context.text.labelMedium!.copyWith(color: c.inkSoft)),
            const SizedBox(height: AppSpace.x2),
            LinearProgressIndicator(
              value: status == DoseStatus.finished ? 1 : (r.treatmentDay(now) / r.totalDays).clamp(0, 1),
              minHeight: 6,
              color: c.action,
              backgroundColor: c.line,
              borderRadius: BorderRadius.circular(3),
              semanticsLabel: 'Avancement du traitement',
            ),
          ],
          if (r.lastTakenAt != null) ...[
            const SizedBox(height: AppSpace.x2),
            Text('Dernière prise ${dayAndTime(r.lastTakenAt!, now)}', style: context.text.bodySmall),
          ],
          if (status == DoseStatus.finished) ...[
            const SizedBox(height: AppSpace.x4),
            AppButton(
              label: 'Prolonger',
              icon: Icons.update_rounded,
              compact: true,
              variant: AppButtonVariant.secondary,
              onPressed: busy ? null : onExtend,
            ),
          ],
          if (canConfirm) ...[
            const SizedBox(height: AppSpace.x4),
            AppButton(
              label: 'Confirmer la prise',
              icon: Icons.check_rounded,
              compact: true,
              variant: needsAction ? AppButtonVariant.success : AppButtonVariant.secondary,
              onPressed: busy ? null : onConfirm,
            ),
          ],
          if (needsAction) ...[
            const SizedBox(height: AppSpace.x2),
            AppButton(
              label: 'Reporter 10 min',
              icon: Icons.snooze_rounded,
              compact: true,
              variant: AppButtonVariant.secondary,
              onPressed: busy ? null : onSnooze,
            ),
          ],
          if (status == DoseStatus.due && r.snoozeGestureEnabled) ...[
            const SizedBox(height: AppSpace.x2),
            Text(
              'Ou posez le téléphone face vers le bas 1 seconde pour reporter.',
              style: context.text.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
