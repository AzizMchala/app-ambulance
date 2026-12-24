import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_status.dart';

class AppointmentQrCard extends StatelessWidget {
  const AppointmentQrCard({
    super.key,
    required this.appointment,
  });

  final Appointment appointment;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isConfirmed = appointment.status == AppointmentStatus.confirmed;
    final token = appointment.qrToken ?? 'PASS-${appointment.id}';

    if (!isConfirmed) {
      return AppCard(
        color: c.surfaceSunken,
        child: Row(
          children: [
            Icon(Icons.qr_code_2_rounded, size: 36, color: c.inkMuted),
            const SizedBox(width: AppSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pass QR de confirmation',
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    appointment.status == AppointmentStatus.pending
                        ? 'Le QR Code de confirmation sera généré dès la validation du rendez-vous par l\'hôpital.'
                        : 'Aucun Pass QR valide pour ce rendez-vous.',
                    style: context.text.bodySmall!.copyWith(color: c.inkMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Pass QR de confirmation',
                  style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpace.x2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: appointment.checkedIn ? c.successTint : c.actionTint,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  appointment.checkedIn ? 'Arrivée enregistrée' : 'Actif pour check-in',
                  style: context.text.labelSmall!.copyWith(
                    color: appointment.checkedIn ? c.success : c.action,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x4),

          GestureDetector(
            onTap: () => _showFullQrDialog(context, token),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.x3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: c.line),
              ),
              child: QrImageView(
                data: token,
                version: QrVersions.auto,
                size: 160.0,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.x2),
          Text(
            'Toucher pour agrandir',
            style: context.text.labelSmall!.copyWith(color: c.inkMuted, fontSize: 10),
          ),
          const SizedBox(height: AppSpace.x4),

          Text(
            'Présentez ce QR Code à l\'accueil de l\'hôpital lors de votre arrivée.',
            style: context.text.bodySmall!.copyWith(
              color: c.inkSoft,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.x3),

          Divider(color: c.line),
          const SizedBox(height: AppSpace.x2),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              Expanded(child: _InfoItem(label: 'Réf. RDV', value: '#${appointment.id}')),
              Expanded(child: _InfoItem(label: 'Service', value: appointment.department)),
              Expanded(child: _InfoItem(label: 'Date', value: Formatters.date(appointment.appointmentDate))),
            ],
          ),
        ],
      ),
    );
  }

  void _showFullQrDialog(BuildContext context, String token) {
    showDialog<void>(
      context: context,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Pass QR — #${appointment.id}',
                  style: context.text.titleLarge,
                ),
                const SizedBox(height: AppSpace.x2),
                Text(
                  appointment.hospitalName,
                  style: context.text.bodyMedium!.copyWith(color: context.colors.inkMuted),
                ),
                const SizedBox(height: AppSpace.x6),
                Container(
                  padding: const EdgeInsets.all(AppSpace.x4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: QrImageView(
                    data: token,
                    version: QrVersions.auto,
                    size: 240.0,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpace.x6),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Fermer'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(label, style: context.text.labelSmall!.copyWith(color: context.colors.inkMuted, fontSize: 10)),
        const SizedBox(height: 2),
        Text(
          value,
          style: context.text.bodySmall!.copyWith(fontWeight: FontWeight.bold),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
