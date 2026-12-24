import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/patient_profile.dart';

/// Passeport médical d'urgence inspiré des fiches cliniques haute lisibilité.
/// Utilise exclusivement les jetons de [AppColors] pour rester cohérent en clair comme en sombre.
class MedicalIdCard extends StatelessWidget {
  const MedicalIdCard({
    super.key,
    required this.profile,
    required this.primaryContact,
    required this.isReady,
    required this.onEditTap,
  });

  final PatientProfile profile;
  final EmergencyContact? primaryContact;
  final bool isReady;
  final VoidCallback onEditTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? c.surfaceSunken : c.ink;
    final cardFg = isDark ? c.ink : c.canvas;
    final cardMuted = isDark ? c.inkMuted : c.canvas.withValues(alpha: 0.72);
    final hairline = isDark ? c.line : c.canvas.withValues(alpha: 0.14);

    final age = profile.dateOfBirth == null ? null : Formatters.computeAge(profile.dateOfBirth!);
    final metaParts = <String>[
      if (age != null) l.profileAgeYears(age),
      if (profile.gender != null) profile.gender!.label(l),
      if (profile.city != null && profile.city!.trim().isNotEmpty) profile.city!.trim(),
    ];

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: isDark ? Border.all(color: c.line) : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -18,
            top: -18,
            child: IgnorePointer(
              child: Icon(
                Icons.local_hospital_rounded,
                size: 132,
                color: cardFg.withValues(alpha: 0.05),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.x5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.monitor_heart_rounded, size: 16, color: c.action),
                    const SizedBox(width: AppSpace.x2),
                    Expanded(
                      child: Text(
                        l.profileCardTitle,
                        style: context.text.labelSmall!.copyWith(
                          color: cardMuted,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                    StatusPill(
                      label: isReady ? l.profileCardReady : l.profileCardIncomplete,
                      tone: isReady ? StatusTone.success : StatusTone.warning,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: cardFg.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: hairline),
                      ),
                      clipBehavior: Clip.antiAlias,
                      alignment: Alignment.center,
                      child: profile.avatarUrl != null && profile.avatarUrl!.isNotEmpty
                          ? Image.network(
                              '${AppConfig.apiBaseUrl}${profile.avatarUrl}',
                              width: 54,
                              height: 54,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Text(
                                profile.initials,
                                style: context.text.titleLarge!.copyWith(color: cardFg),
                              ),
                            )
                          : Text(
                              profile.initials,
                              style: context.text.titleLarge!.copyWith(color: cardFg),
                            ),
                    ),
                    const SizedBox(width: AppSpace.x4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.fullName,
                            style: context.text.headlineSmall!.copyWith(color: cardFg),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            metaParts.isEmpty ? l.commonNotProvided : metaParts.join(' · '),
                            style: context.text.bodySmall!.copyWith(color: cardMuted),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpace.x3),
                    _BloodBadge(
                      bloodType: profile.bloodType,
                      onTap: onEditTap,
                      hairline: hairline,
                      cardFg: cardFg,
                      cardMuted: cardMuted,
                    ),
                  ],
                ),
                if (profile.hasAllergies) ...[
                  const SizedBox(height: AppSpace.x4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.x3, vertical: AppSpace.x2 + 2),
                    decoration: BoxDecoration(
                      color: c.dangerTint,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 18, color: c.onDangerTint),
                        const SizedBox(width: AppSpace.x2),
                        Expanded(
                          child: Text(
                            '${l.profileAllergyAlertPrefix} : ${profile.allergies!}',
                            style: context.text.labelMedium!.copyWith(
                              color: c.onDangerTint,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpace.x4),
                Divider(color: hairline, height: 1),
                const SizedBox(height: AppSpace.x3),
                Row(
                  children: [
                    Expanded(
                      child: _CardMetaChip(
                        icon: Icons.phone_outlined,
                        label: profile.phone ?? l.commonNotProvided,
                        color: cardMuted,
                      ),
                    ),
                    const SizedBox(width: AppSpace.x3),
                    Expanded(
                      child: _CardMetaChip(
                        icon: Icons.verified_user_outlined,
                        label: primaryContact?.fullName ?? l.profileContactsEmptyTitle,
                        color: cardMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BloodBadge extends StatelessWidget {
  const _BloodBadge({
    required this.bloodType,
    required this.onTap,
    required this.hairline,
    required this.cardFg,
    required this.cardMuted,
  });

  final BloodType? bloodType;
  final VoidCallback onTap;
  final Color hairline;
  final Color cardFg;
  final Color cardMuted;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hasType = bloodType != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: Container(
        constraints: const BoxConstraints(minWidth: 64),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.x3, vertical: AppSpace.x2 + 2),
        decoration: BoxDecoration(
          color: hasType ? c.action : cardFg.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: hasType ? null : Border.all(color: hairline),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.water_drop_rounded,
              size: 16,
              color: hasType ? c.onAction : cardMuted,
            ),
            const SizedBox(height: 2),
            Text(
              bloodType?.label ?? '—',
              style: context.text.titleLarge!.copyWith(
                color: hasType ? c.onAction : cardFg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardMetaChip extends StatelessWidget {
  const _CardMetaChip({required this.icon, required this.label, required this.color});

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: context.text.bodySmall!.copyWith(color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
