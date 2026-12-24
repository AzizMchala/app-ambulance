import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/patient_profile.dart';

class EmergencyContactCard extends StatelessWidget {
  const EmergencyContactCard({
    super.key,
    required this.contact,
    required this.onEdit,
    required this.onDelete,
    required this.onSetPrimary,
    this.busy = false,
  });

  final EmergencyContact contact;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSetPrimary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x4),
      borderSide: contact.isPrimary ? BorderSide(color: c.action.withValues(alpha: 0.4), width: 1.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (contact.isPrimary) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: StatusPill(label: l.profilePrimaryContactBadge, tone: StatusTone.info),
            ),
            const SizedBox(height: AppSpace.x3),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: contact.isPrimary ? c.actionTint : c.surfaceSunken,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  contact.initials,
                  style: context.text.titleSmall!.copyWith(
                    color: contact.isPrimary ? c.onActionTint : c.inkSoft,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(contact.fullName, style: context.text.titleMedium),
                    if (contact.relationship != null && contact.relationship!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(contact.relationship!, style: context.text.bodySmall),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.x3, vertical: AppSpace.x2 + 2),
            decoration: BoxDecoration(
              color: c.canvas,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Icon(Icons.phone_outlined, size: 18, color: c.inkSoft),
                const SizedBox(width: AppSpace.x2),
                Expanded(child: SelectableText(contact.phone, style: context.text.titleSmall)),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x3),
          Row(
            children: [
              if (!contact.isPrimary)
                Expanded(
                  child: AppButton(
                    label: l.profileSetAsPrimary,
                    icon: Icons.star_outline_rounded,
                    variant: AppButtonVariant.secondary,
                    compact: true,
                    loading: busy,
                    onPressed: busy ? null : onSetPrimary,
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: AppSpace.x2),
              IconButton(
                tooltip: l.commonEdit,
                onPressed: busy ? null : onEdit,
                icon: Icon(Icons.edit_outlined, color: c.inkSoft),
              ),
              IconButton(
                tooltip: l.commonDelete,
                onPressed: busy ? null : onDelete,
                icon: Icon(Icons.delete_outline_rounded, color: c.onDangerTint),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
