import 'package:flutter/material.dart';

import '../../../../app/theme/app_tokens.dart';
import '../../../../shared/widgets/app_button.dart';

class CancelAppointmentDialog extends StatelessWidget {
  const CancelAppointmentDialog({
    super.key,
    required this.hospitalName,
    required this.dateStr,
  });

  final String hospitalName;
  final String dateStr;

  static Future<bool?> show(BuildContext context, {required String hospitalName, required String dateStr}) {
    return showDialog<bool>(
      context: context,
      builder: (_) => CancelAppointmentDialog(
        hospitalName: hospitalName,
        dateStr: dateStr,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Annuler le rendez-vous ?'),
      content: Text(
        'Êtes-vous sûr de vouloir annuler votre rendez-vous à $hospitalName prévu le $dateStr ?\n\nCette action informera l\'hôpital de l\'annulation.',
      ),
      actionsPadding: const EdgeInsets.all(AppSpace.x4),
      actions: [
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: 'Conserver',
                variant: AppButtonVariant.secondary,
                compact: true,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ),
            const SizedBox(width: AppSpace.x3),
            Expanded(
              child: AppButton(
                label: 'Oui, annuler',
                variant: AppButtonVariant.danger,
                compact: true,
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
