import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/medication_reminder.dart';
import 'treatment_days_field.dart';

/// Demande combien de jours ajouter à un traitement limité. Renvoie le nouveau dernier jour, ou `null`.
class ExtendTreatmentSheet extends StatefulWidget {
  const ExtendTreatmentSheet({super.key, required this.reminder});

  final MedicationReminder reminder;

  static Future<DateTime?> show(BuildContext context, MedicationReminder reminder) => showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => ExtendTreatmentSheet(reminder: reminder),
  );

  @override
  State<ExtendTreatmentSheet> createState() => _ExtendTreatmentSheetState();
}

class _ExtendTreatmentSheetState extends State<ExtendTreatmentSheet> {
  final _form = GlobalKey<FormState>();
  final _days = TextEditingController(text: '3');

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  DateTime? get _newEnd {
    final days = TreatmentDaysField.parse(_days.text);
    return days == null ? null : widget.reminder.extendedEnd(DateTime.now(), days);
  }

  void _submit() {
    if (_form.currentState!.validate()) Navigator.of(context).pop(_newEnd);
  }

  @override
  Widget build(BuildContext context) {
    final newEnd = _newEnd;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.x2, AppSpace.gutter, AppSpace.x6),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Prolonger le traitement', style: context.text.headlineMedium),
              const SizedBox(height: AppSpace.x1),
              Text(
                '${widget.reminder.medicationName} : prolongez seulement si votre médecin ou votre pharmacien '
                'l\'a demandé.',
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: AppSpace.x5),
              TreatmentDaysField(
                controller: _days,
                label: 'Jours à ajouter',
                shortcuts: const [1, 3, 5, 7, 14],
                enabled: true,
                onChanged: () => setState(() {}),
              ),
              if (newEnd != null) ...[
                const SizedBox(height: AppSpace.x3),
                Text('Nouveau dernier jour : ${Formatters.date(newEnd)}', style: context.text.titleSmall),
              ],
              const SizedBox(height: AppSpace.x6),
              AppButton(label: 'Prolonger', onPressed: _submit),
              const SizedBox(height: AppSpace.x2),
              AppButton(
                label: AppLocalizations.of(context).commonCancel,
                variant: AppButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
