import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/section_card.dart';
import '../providers/crew_provider.dart';
import '../../domain/models/crew_member.dart';

class AmbulanceCrewScreen extends ConsumerWidget {
  const AmbulanceCrewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ambulanceId = ref.watch(selectedAmbulanceIdProvider);
    final crewAsync = ref.watch(ambulanceCrewProvider(ambulanceId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Équipe de l\'ambulance'),
        actions: [
          IconButton(
            icon: const Icon(Icons.people_outline_rounded),
            tooltip: 'Gestion des membres',
            onPressed: () => context.push('/crew/members'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(ambulanceCrewProvider(ambulanceId)),
          ),
        ],
      ),
      body: crewAsync.when(
        loading: () => const LoadingIndicator(message: 'Chargement de l\'équipe...'),
        error: (err, stack) => ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.invalidate(ambulanceCrewProvider(ambulanceId)),
        ),
        data: (crew) {
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(ambulanceCrewProvider(ambulanceId)),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Ambulance Card Header
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.airport_shuttle_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  crew.ambulanceLabel.isEmpty ? 'Ambulance $ambulanceId' : crew.ambulanceLabel,
                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Immatriculation: ${crew.ambulanceRegistration}',
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.onPrimaryContainer.withValues(alpha: 0.8),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: crew.hasAssignedTeam
                                ? StatusBadge.activeTeam()
                                : StatusBadge.noTeam(),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Team Composition Summary Card
                  SectionCard(
                    title: 'Composition de l\'Équipe',
                    icon: Icons.groups_rounded,
                    trailing: TextButton.icon(
                      onPressed: () => context.push('/crew/assign'),
                      icon: const Icon(Icons.edit_rounded, size: 16),
                      label: const Text('Gérer l\'équipe'),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Chip(
                              avatar: const Icon(Icons.person_pin_rounded, size: 16),
                              label: Text('${crew.teamCount} membre(s) affecté(s)'),
                              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                            ),
                            Text(
                              crew.compositionSummary,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        'Membres affectés (${crew.members.length})',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => context.push('/crew/assign'),
                        icon: const Icon(Icons.person_add_rounded, size: 18),
                        label: const Text('Affecter des membres'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: Size.zero,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (crew.members.isEmpty)
                    EmptyStateView(
                      title: 'Aucune équipe affectée',
                      message: 'Cette ambulance n\'a actuellement aucun membre d\'équipe associé.',
                      icon: Icons.group_off_rounded,
                      action: ElevatedButton.icon(
                        onPressed: () => context.push('/crew/assign'),
                        icon: const Icon(Icons.add),
                        label: const Text('Composer l\'équipe'),
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: crew.members.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final member = crew.members[index];
                        return _CrewMemberTile(
                          member: member,
                          onTap: () => context.push('/crew/member/${member.id}'),
                          onRemove: () async {
                            final confirm = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Retirer du membre'),
                                content: Text('Voulez-vous retirer ${member.fullName} de cette ambulance ?'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('Annuler'),
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Theme.of(context).colorScheme.error,
                                    ),
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('Retirer'),
                                  ),
                                ],
                              ),
                            );

                            if (confirm == true) {
                              await ref.read(crewRepositoryProvider).removeMemberFromAmbulance(
                                    crew.ambulanceId,
                                    member.id,
                                  );
                              ref.invalidate(ambulanceCrewProvider(crew.ambulanceId));
                              ref.read(crewListNotifierProvider.notifier).loadMembers();
                            }
                          },
                        );
                      },
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CrewMemberTile extends StatelessWidget {
  final CrewMember member;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _CrewMemberTile({
    required this.member,
    required this.onTap,
    required this.onRemove,
  });

  IconData _getRoleIcon(CrewRole role) {
    switch (role) {
      case CrewRole.chauffeur:
        return Icons.directions_car_rounded;
      case CrewRole.ambulancier:
        return Icons.medical_services_rounded;
      case CrewRole.infirmier:
        return Icons.local_hospital_rounded;
      case CrewRole.medecin:
        return Icons.health_and_safety_rounded;
    }
  }

  Color _getRoleColor(CrewRole role, BuildContext context) {
    switch (role) {
      case CrewRole.chauffeur:
        return Colors.blue.shade700;
      case CrewRole.ambulancier:
        return Colors.teal.shade700;
      case CrewRole.infirmier:
        return Colors.purple.shade700;
      case CrewRole.medecin:
        return Colors.indigo.shade800;
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleColor = _getRoleColor(member.role, context);

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: roleColor.withValues(alpha: 0.15),
          child: Icon(_getRoleIcon(member.role), color: roleColor),
        ),
        title: Text(
          member.fullName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: roleColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                member.role.label,
                style: TextStyle(
                  color: roleColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
            if (member.phone != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.phone_outlined, size: 12, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(member.phone!, style: const TextStyle(fontSize: 12, color: Colors.black87)),
                ],
              ),
            ],
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.remove_circle_outline_rounded, color: Colors.red),
          tooltip: 'Retirer de l\'ambulance',
          onPressed: onRemove,
        ),
      ),
    );
  }
}
