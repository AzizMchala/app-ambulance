import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/failure_messages.dart';
import '../../../core/services/dialer.dart';
import '../../../core/theme/widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/session_controller.dart';
import '../data/crew_repository.dart';
import '../domain/crew.dart';
import 'widgets/assign_crew_sheet.dart';
import 'widgets/member_form_sheet.dart';

/// Équipes des ambulances et annuaire des membres (E6).
/// L'hôpital gère l'annuaire ; un ambulancier compose l'équipe de son véhicule.
class CrewTab extends ConsumerWidget {
  const CrewTab({super.key});

  Future<void> _open(BuildContext context, WidgetRef ref, Widget sheet, String success) async {
    final saved = await showModalBottomSheet<bool>(context: context, isScrollControlled: true, builder: (_) => sheet);
    if (saved != true) return;
    ref.invalidate(crewOverviewProvider);
    if (context.mounted) AppFeedback.toast(context, success);
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, CrewMember member) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Retirer ${member.fullName} ?',
      body: 'Ce membre quitte l’annuaire et son ambulance. Les rapports passés gardent son nom.',
      confirmLabel: 'Retirer',
      cancelLabel: 'Garder',
      danger: true,
    );
    if (!ok) return;
    try {
      await ref.read(crewRepositoryProvider).removeMember(member.id);
      ref.invalidate(crewOverviewProvider);
    } on AppFailure catch (f) {
      if (context.mounted) AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), f), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final overview = ref.watch(crewOverviewProvider);
    final manager = ref.watch(sessionControllerProvider).value?.isParamedic == false;

    return switch (overview) {
      AsyncValue(:final value?) => RefreshIndicator(
        onRefresh: () => ref.refresh(crewOverviewProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(top: AppSpace.x5, bottom: AppSpace.x10),
          children: [
            ContentFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionLabel('Ambulances'),
                  if (value.ambulances.isEmpty)
                    InlineNotice(
                      tone: NoticeTone.info,
                      message: manager
                          ? 'Ajoutez d’abord une ambulance dans l’onglet Ambulances.'
                          : 'Aucune ambulance ne vous est affectée. L’hôpital doit vous en attribuer une.',
                    ),
                  for (final ambulance in value.ambulances)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.x3),
                      child: _AmbulanceTeamCard(
                        ambulance: ambulance,
                        team: [for (final m in value.members) if (m.ambulanceId == ambulance.id) m],
                        onTap: () => _open(
                          context,
                          ref,
                          AssignCrewSheet(ambulance: ambulance, members: value.members),
                          'Équipe enregistrée.',
                        ),
                      ),
                    ),
                  const SizedBox(height: AppSpace.x5),
                  SectionLabel(
                    'Membres',
                    trailing: manager
                        ? TextButton.icon(
                            onPressed: () => _open(context, ref, const MemberFormSheet(), 'Membre ajouté.'),
                            icon: const Icon(Icons.add_rounded, size: 20),
                            label: const Text('Ajouter'),
                          )
                        : null,
                  ),
                  if (value.members.isEmpty) Text('Aucun membre dans l’annuaire.', style: context.text.bodyMedium),
                  for (final member in value.members)
                    _MemberRow(
                      member: member,
                      onEdit: manager
                          ? () => _open(context, ref, MemberFormSheet(member: member), 'Membre mis à jour.')
                          : null,
                      onRemove: manager ? () => _remove(context, ref, member) : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      AsyncError(:final error) => ErrorView(
        message: failureMessage(l, error is AppFailure ? error : UnexpectedFailure(error)),
        onRetry: () => ref.invalidate(crewOverviewProvider),
      ),
      _ => const LoadingView(),
    };
  }
}

class _AmbulanceTeamCard extends StatelessWidget {
  const _AmbulanceTeamCard({required this.ambulance, required this.team, required this.onTap});

  final CrewAmbulance ambulance;
  final List<CrewMember> team;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      borderSide: BorderSide(color: c.line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ambulance.label, style: context.text.titleLarge),
                    Text(ambulance.registration, style: context.text.bodySmall),
                  ],
                ),
              ),
              Text('Composer', style: context.text.labelMedium!.copyWith(color: c.action)),
              Icon(Icons.chevron_right_rounded, color: c.action),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          if (team.isEmpty)
            Text('Aucune équipe affectée', style: context.text.bodyMedium)
          else
            for (final member in team)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.x1),
                child: Row(
                  children: [
                    Icon(member.role.icon, size: 18, color: c.inkSoft),
                    const SizedBox(width: AppSpace.x2),
                    Expanded(child: Text(member.fullName, style: context.text.titleSmall)),
                    Text(member.role.label, style: context.text.bodySmall),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, this.onEdit, this.onRemove});

  final CrewMember member;
  final VoidCallback? onEdit;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final phone = member.phone;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.x2),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Row(
        children: [
          IconBadge(icon: member.role.icon, background: c.surfaceSunken, foreground: c.inkSoft, size: 40),
          const SizedBox(width: AppSpace.x3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(member.fullName, style: context.text.titleSmall),
                Text(
                  [member.role.label, member.ambulanceRegistration ?? 'Disponible'].join(' · '),
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          if (phone != null)
            IconButton(
              tooltip: 'Appeler ${member.fullName}',
              onPressed: () => openDialer(phone),
              icon: Icon(Icons.phone_outlined, color: c.action, size: 22),
            ),
          if (onEdit != null)
            PopupMenuButton<VoidCallback>(
              tooltip: 'Actions pour ${member.fullName}',
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                PopupMenuItem(value: onEdit, child: const Text('Modifier')),
                PopupMenuItem(value: onRemove, child: const Text('Retirer')),
              ],
            ),
        ],
      ),
    );
  }
}
