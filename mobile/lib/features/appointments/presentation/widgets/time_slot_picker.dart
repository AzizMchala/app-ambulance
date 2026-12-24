import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../domain/entities/appointment_time_slot.dart';

class TimeSlotPicker extends StatelessWidget {
  const TimeSlotPicker({
    super.key,
    required this.slots,
    required this.selectedSlot,
    required this.onSlotSelected,
  });

  final List<AppointmentTimeSlot> slots;
  final String? selectedSlot;
  final ValueChanged<String> onSlotSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final availableCount = slots.where((s) => s.isAvailable).length;

    if (slots.isEmpty || availableCount == 0) {
      return AppCard(
        color: c.warningTint,
        padding: const EdgeInsets.all(AppSpace.x4),
        child: Row(
          children: [
            Icon(Icons.event_busy_rounded, color: c.warning, size: 24),
            const SizedBox(width: AppSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aucun créneau disponible',
                    style: context.text.titleSmall!.copyWith(
                      fontWeight: FontWeight.bold,
                      color: c.warning,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tous les créneaux sont réservés pour cette date. Veuillez choisir une autre date.',
                    style: context.text.bodySmall!.copyWith(color: c.ink),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Créneaux horaires',
              style: context.text.labelSmall!.copyWith(
                color: c.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: c.successTint,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                '$availableCount dispo${availableCount > 1 ? 's' : ''}',
                style: context.text.labelSmall!.copyWith(
                  color: c.success,
                  fontWeight: FontWeight.bold,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.x2),

        Wrap(
          spacing: AppSpace.x2,
          runSpacing: AppSpace.x2,
          children: slots.map((item) {
            final isSelected = item.slot == selectedSlot;
            final isAvailable = item.isAvailable;

            final bg = isSelected
                ? c.action
                : isAvailable
                    ? c.surface
                    : c.surfaceSunken;

            final fg = isSelected
                ? c.onAction
                : isAvailable
                    ? c.ink
                    : c.inkMuted;

            final side = isSelected
                ? BorderSide.none
                : BorderSide(color: isAvailable ? c.line : Colors.transparent);

            return Material(
              color: bg,
              borderRadius: BorderRadius.circular(AppRadius.md),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: isAvailable ? () => onSlotSelected(item.slot) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.x3,
                    vertical: AppSpace.x3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: side != BorderSide.none ? Border.fromBorderSide(side) : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.slot,
                        style: context.text.bodyMedium!.copyWith(
                          color: fg,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                          decoration: isAvailable ? TextDecoration.none : TextDecoration.lineThrough,
                        ),
                      ),
                      if (!isAvailable) ...[
                        const SizedBox(width: AppSpace.x1),
                        Icon(Icons.block, size: 14, color: c.inkMuted),
                      ],
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
