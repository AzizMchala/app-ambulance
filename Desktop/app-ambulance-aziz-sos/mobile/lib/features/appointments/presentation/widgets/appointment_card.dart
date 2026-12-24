import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/appointment.dart';
import 'appointment_status_style.dart';

class AppointmentCard extends StatelessWidget {
  const AppointmentCard({
    super.key,
    required this.appointment,
    required this.onTap,
  });

  final Appointment appointment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = statusToneColors(context, appointment.status.tone);
    final dateFormatted = Formatters.date(appointment.appointmentDate);

    return AppCard(
      onTap: onTap,
      semanticLabel:
          'Rendez-vous à ${appointment.hospitalName}, le $dateFormatted à ${appointment.timeSlot}, Statut: ${appointment.status.label}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: appointment.status.icon,
                background: tone.background,
                foreground: tone.foreground,
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appointment.hospitalName,
                      style: context.text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      appointment.department,
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: appointment.status.label,
                tone: appointment.status.tone,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x4),
          Wrap(
            spacing: AppSpace.x4,
            runSpacing: AppSpace.x2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.calendar_today_outlined, size: 16, color: c.inkSoft),
                  const SizedBox(width: AppSpace.x2),
                  Text(
                    dateFormatted,
                    style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.access_time_rounded, size: 16, color: c.inkSoft),
                  const SizedBox(width: AppSpace.x2),
                  Text(
                    appointment.timeSlot,
                    style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          Text(
            'Motif : ${appointment.reason}',
            style: context.text.bodyMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpace.x3),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Voir les détails',
                style: context.text.labelMedium!.copyWith(
                  color: c.action,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: AppSpace.x1),
              Icon(Icons.chevron_right, size: 18, color: c.action),
            ],
          ),
        ],
      ),
    );
  }
}
