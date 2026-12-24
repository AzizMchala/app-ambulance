import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_status.dart';
import 'appointment_status_style.dart';

class HospitalAppointmentRequestCard extends StatelessWidget {
  const HospitalAppointmentRequestCard({
    super.key,
    required this.appointment,
    required this.onAccept,
    required this.onReject,
  });

  final Appointment appointment;
  final VoidCallback onAccept;
  final ValueChanged<String?> onReject;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final isPending = appointment.status == AppointmentStatus.pending;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Demande #${appointment.id}',
                  style: context.text.titleSmall!.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              StatusPill(
                label: appointment.status.label,
                tone: appointment.status.tone,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),

          Row(
            children: [
              Icon(Icons.apartment_rounded, size: 18, color: c.action),
              const SizedBox(width: AppSpace.x2),
              Expanded(
                child: Text(
                  '${appointment.hospitalName} · ${appointment.department}',
                  style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x2),

          Row(
            children: [
              Icon(Icons.calendar_month_rounded, size: 18, color: c.inkMuted),
              const SizedBox(width: AppSpace.x2),
              Text(
                '${Formatters.date(appointment.appointmentDate)} à ${appointment.timeSlot}',
                style: context.text.bodyMedium!.copyWith(
                  fontWeight: FontWeight.bold,
                  color: c.action,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),

          Container(
            padding: const EdgeInsets.all(AppSpace.x3),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Motif de consultation :',
                  style: context.text.labelSmall!.copyWith(color: c.inkMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  appointment.reason,
                  style: context.text.bodySmall!.copyWith(fontWeight: FontWeight.w500),
                ),
                if (appointment.additionalInfo != null && appointment.additionalInfo!.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.x2),
                  Text(
                    'Notes complémentaires : ${appointment.additionalInfo}',
                    style: context.text.bodySmall!.copyWith(color: c.inkSoft, fontStyle: FontStyle.italic),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x2),

          Text(
            'Reçue : ${Formatters.relative(l, appointment.createdAt)}',
            style: context.text.labelSmall!.copyWith(color: c.inkMuted, fontSize: 10),
          ),

          if (isPending) ...[
            const SizedBox(height: AppSpace.x4),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Refuser',
                    variant: AppButtonVariant.secondary,
                    compact: true,
                    onPressed: () => _showRejectSheet(context),
                  ),
                ),
                const SizedBox(width: AppSpace.x3),
                Expanded(
                  child: AppButton(
                    label: 'Accepter',
                    compact: true,
                    onPressed: onAccept,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showRejectSheet(BuildContext context) {
    final reasonCtrl = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpace.x6,
            right: AppSpace.x6,
            top: AppSpace.x6,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + AppSpace.x6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Refuser la demande #${appointment.id}',
                style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppSpace.x2),
              Text(
                'Indiquez optionnellement un motif de refus qui sera transmis au patient.',
                style: context.text.bodySmall,
              ),
              const SizedBox(height: AppSpace.x4),
              TextField(
                controller: reasonCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Motif du refus (optionnel)',
                  hintText: 'ex: Créneau complet, médecin absent...',
                ),
              ),
              const SizedBox(height: AppSpace.x6),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: const Text('Annuler'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x3),
                  Expanded(
                    child: AppButton(
                      label: 'Confirmer le refus',
                      variant: AppButtonVariant.danger,
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        onReject(reasonCtrl.text.trim().isEmpty ? null : reasonCtrl.text.trim());
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
