import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../providers/crew_provider.dart';
import '../../domain/models/crew_member.dart';

class CrewMembersManagementScreen extends ConsumerWidget {
  const CrewMembersManagementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(crewListNotifierProvider);
    final notifier = ref.read(crewListNotifierProvider.notifier);

    final filteredMembers = state.members.where((m) {
      if (state.selectedRoleFilter == null || state.selectedRoleFilter == 'Tous') {
        return true;
      }
      return m.role.label == state.selectedRoleFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des membres'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => notifier.loadMembers(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddOrEditMemberDialog(context, ref),
        icon: const Icon(Icons.person_add_rounded),
        label: const Text('Nouveau membre'),
      ),
      body: Column(
        children: [
          // Filter Chips Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Theme.of(context).colorScheme.surface,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('Tous', state.selectedRoleFilter, notifier),
                  const SizedBox(width: 8),
                  _buildFilterChip('Chauffeur', state.selectedRoleFilter, notifier),
                  const SizedBox(width: 8),
                  _buildFilterChip('Ambulancier', state.selectedRoleFilter, notifier),
                  const SizedBox(width: 8),
                  _buildFilterChip('Infirmier', state.selectedRoleFilter, notifier),
                  const SizedBox(width: 8),
                  _buildFilterChip('Médecin', state.selectedRoleFilter, notifier),
                ],
              ),
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: state.isLoading
                ? const LoadingIndicator(message: 'Chargement de la liste des membres...')
                : state.errorMessage != null
                    ? ErrorStateView(
                        message: state.errorMessage!,
                        onRetry: () => notifier.loadMembers(),
                      )
                    : filteredMembers.isEmpty
                        ? EmptyStateView(
                            title: 'Aucun membre trouvé',
                            message: 'Aucun membre d\'équipe ne correspond au filtre sélectionné.',
                            icon: Icons.people_outline_rounded,
                            action: ElevatedButton.icon(
                              onPressed: () => _showAddOrEditMemberDialog(context, ref),
                              icon: const Icon(Icons.add),
                              label: const Text('Ajouter un membre'),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredMembers.length,
                            separatorBuilder: (ctx, i) => const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final member = filteredMembers[i];
                              return Card(
                                child: ListTile(
                                  onTap: () => context.push('/crew/member/${member.id}'),
                                  leading: CircleAvatar(
                                    backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                                    child: Text(
                                      member.firstName.isNotEmpty ? member.firstName[0] : 'M',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    member.fullName,
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: Theme.of(context).colorScheme.secondaryContainer,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              member.role.label,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Theme.of(context).colorScheme.onSecondaryContainer,
                                              ),
                                            ),
                                          ),
                                          if (member.assignedAmbulanceRegistration != null)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: Colors.blue.shade50,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: Colors.blue.shade200),
                                              ),
                                              child: Text(
                                                'Ambulance: ${member.assignedAmbulanceRegistration}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.blue.shade900,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (member.qualification != null) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          member.qualification!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                                        ),
                                      ],
                                    ],
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (val) async {
                                      if (val == 'edit') {
                                        _showAddOrEditMemberDialog(context, ref, member: member);
                                      } else if (val == 'delete') {
                                        final confirm = await showDialog<bool>(
                                          context: context,
                                          builder: (c) => AlertDialog(
                                            title: const Text('Supprimer le membre'),
                                            content: Text('Voulez-vous supprimer ${member.fullName} ?'),
                                            actions: [
                                              TextButton(
                                                onPressed: () => Navigator.pop(c, false),
                                                child: const Text('Annuler'),
                                              ),
                                              ElevatedButton(
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: Colors.red,
                                                ),
                                                onPressed: () => Navigator.pop(c, true),
                                                child: const Text('Supprimer'),
                                              ),
                                            ],
                                          ),
                                        );

                                        if (confirm == true) {
                                          await notifier.deleteMember(member.id);
                                        }
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Row(
                                          children: [
                                            Icon(Icons.edit_outlined, size: 18),
                                            SizedBox(width: 8),
                                            Text('Modifier'),
                                          ],
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Row(
                                          children: [
                                            Icon(Icons.delete_outline, color: Colors.red, size: 18),
                                            SizedBox(width: 8),
                                            Text('Supprimer', style: TextStyle(color: Colors.red)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, String? selected, CrewListNotifier notifier) {
    final isSelected = (selected == null && label == 'Tous') || selected == label;
    return ChoiceChip(
      showCheckmark: false,
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : null,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        ),
      ),
      selected: isSelected,
      selectedColor: const Color(0xFF005AC1),
      onSelected: (val) {
        if (val) {
          notifier.filterByRole(label == 'Tous' ? null : label);
        }
      },
    );
  }

  void _showAddOrEditMemberDialog(BuildContext context, WidgetRef ref, {CrewMember? member}) {
    final formKey = GlobalKey<FormState>();
    final firstNameCtrl = TextEditingController(text: member?.firstName ?? '');
    final lastNameCtrl = TextEditingController(text: member?.lastName ?? '');
    final phoneCtrl = TextEditingController(text: member?.phone ?? '');
    final emailCtrl = TextEditingController(text: member?.email ?? '');
    final qualifCtrl = TextEditingController(text: member?.qualification ?? '');
    CrewRole selectedRole = member?.role ?? CrewRole.ambulancier;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                top: 20,
                left: 20,
                right: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member == null ? 'Ajouter un membre d\'équipe' : 'Modifier le membre',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: firstNameCtrl,
                        decoration: const InputDecoration(labelText: 'Prénom *'),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Veuillez saisir un prénom' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: lastNameCtrl,
                        decoration: const InputDecoration(labelText: 'Nom *'),
                        validator: (val) => val == null || val.trim().isEmpty ? 'Veuillez saisir un nom' : null,
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<CrewRole>(
                        initialValue: selectedRole,
                        decoration: const InputDecoration(labelText: 'Rôle dans l\'équipe *'),
                        items: CrewRole.values.map((role) {
                          return DropdownMenuItem(
                            value: role,
                            child: Text(role.label),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setModalState(() => selectedRole = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: phoneCtrl,
                        decoration: const InputDecoration(labelText: 'Téléphone'),
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: emailCtrl,
                        decoration: const InputDecoration(labelText: 'Email'),
                        keyboardType: TextInputType.emailAddress,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: qualifCtrl,
                        decoration: const InputDecoration(labelText: 'Qualifications / Habilitations'),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: () async {
                          if (formKey.currentState!.validate()) {
                            final newMember = CrewMember(
                              id: member?.id ?? '',
                              firstName: firstNameCtrl.text.trim(),
                              lastName: lastNameCtrl.text.trim(),
                              role: selectedRole,
                              phone: phoneCtrl.text.trim().isEmpty ? null : phoneCtrl.text.trim(),
                              email: emailCtrl.text.trim().isEmpty ? null : emailCtrl.text.trim(),
                              qualification: qualifCtrl.text.trim().isEmpty ? null : qualifCtrl.text.trim(),
                              active: true,
                              assignedAmbulanceId: member?.assignedAmbulanceId,
                              assignedAmbulanceRegistration: member?.assignedAmbulanceRegistration,
                            );

                            final notifier = ref.read(crewListNotifierProvider.notifier);
                            bool ok = false;
                            if (member == null) {
                              ok = await notifier.addMember(newMember);
                            } else {
                              ok = await notifier.updateMember(newMember);
                            }

                            if (ok && ctx.mounted) {
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    member == null ? 'Membre ajouté avec succès' : 'Membre mis à jour',
                                  ),
                                ),
                              );
                            }
                          }
                        },
                        child: Text(member == null ? 'Ajouter' : 'Enregistrer'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
