import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../providers/crew_provider.dart';

class AssignCrewScreen extends ConsumerStatefulWidget {
  const AssignCrewScreen({super.key});

  @override
  ConsumerState<AssignCrewScreen> createState() => _AssignCrewScreenState();
}

class _AssignCrewScreenState extends ConsumerState<AssignCrewScreen> {
  final Set<String> _selectedMemberIds = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      _loadCurrentAssignments();
    });
  }

  void _loadCurrentAssignments() async {
    final ambulanceId = ref.read(selectedAmbulanceIdProvider);
    final crew = await ref.read(ambulanceCrewProvider(ambulanceId).future);
    setState(() {
      _selectedMemberIds.clear();
      _selectedMemberIds.addAll(crew.members.map((m) => m.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final ambulanceId = ref.watch(selectedAmbulanceIdProvider);
    final crewListState = ref.watch(crewListNotifierProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Affectation de l\'équipe'),
      ),
      body: crewListState.isLoading
          ? const LoadingIndicator(message: 'Chargement des membres...')
          : crewListState.errorMessage != null
              ? ErrorStateView(
                  message: crewListState.errorMessage!,
                  onRetry: () => ref.read(crewListNotifierProvider.notifier).loadMembers(),
                )
              : Column(
                  children: [
                    Container(
                      color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5),
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Sélectionnez les membres à affecter à cette ambulance. Vous devez inclure au minimum un chauffeur et un ambulancier.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: crewListState.members.length,
                        itemBuilder: (ctx, i) {
                          final member = crewListState.members[i];
                          final isSelected = _selectedMemberIds.contains(member.id);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: isSelected
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: CheckboxListTile(
                              value: isSelected,
                              title: Text(
                                member.fullName,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${member.role.label}${member.qualification != null ? ' - ${member.qualification}' : ''}',
                              ),
                              secondary: CircleAvatar(
                                child: Text(member.role.label[0]),
                              ),
                              onChanged: (checked) {
                                setState(() {
                                  if (checked == true) {
                                    _selectedMemberIds.add(member.id);
                                  } else {
                                    _selectedMemberIds.remove(member.id);
                                  }
                                });
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : () => _saveAssignments(ambulanceId),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.check_rounded),
                        label: Text(_isSaving ? 'Enregistrement...' : 'Enregistrer la composition (${_selectedMemberIds.length})'),
                      ),
                    ),
                  ],
                ),
    );
  }

  Future<void> _saveAssignments(String ambulanceId) async {
    setState(() => _isSaving = true);
    try {
      final repo = ref.read(crewRepositoryProvider);
      await repo.assignCrewToAmbulance(ambulanceId, _selectedMemberIds.toList());
      ref.invalidate(ambulanceCrewProvider(ambulanceId));
      ref.read(crewListNotifierProvider.notifier).loadMembers();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Composition de l\'équipe enregistrée avec succès')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: ${e.toString()}'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
