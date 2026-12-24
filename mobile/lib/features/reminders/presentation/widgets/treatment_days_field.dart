import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';

/// Durée maximale d'un traitement limité, comme sur le serveur.
const maxTreatmentDays = 365;

/// Saisie d'un nombre de jours, avec les durées courantes en raccourci.
class TreatmentDaysField extends StatelessWidget {
  const TreatmentDaysField({
    super.key,
    required this.controller,
    required this.label,
    required this.shortcuts,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final List<int> shortcuts;
  final bool enabled;
  final VoidCallback onChanged;

  /// Nombre de jours saisi, ou `null` s'il n'est pas valable.
  static int? parse(String text) {
    final days = int.tryParse(text.trim());
    return days != null && days >= 1 && days <= maxTreatmentDays ? days : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.number,
          maxLength: 3,
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.event_repeat_rounded),
            counterText: '',
          ),
          validator: (v) => parse(v ?? '') == null ? 'Entre 1 et $maxTreatmentDays jours.' : null,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: AppSpace.x2),
        Wrap(
          spacing: AppSpace.x2,
          runSpacing: AppSpace.x1,
          children: [
            for (final days in shortcuts)
              ActionChip(
                label: Text('$days j'),
                backgroundColor: c.surfaceSunken,
                side: BorderSide(color: c.line),
                labelStyle: context.text.labelMedium!.copyWith(color: c.ink),
                onPressed: enabled
                    ? () {
                        controller.text = '$days';
                        onChanged();
                      }
                    : null,
              ),
          ],
        ),
      ],
    );
  }
}
