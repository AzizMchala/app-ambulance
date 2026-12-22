import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:projet/core/network/dio_client.dart';
import '../../data/repositories/crew_repository.dart';
import '../../domain/models/crew_member.dart';
import '../../domain/models/ambulance_crew.dart';

final crewRepositoryProvider = Provider<ICrewRepository>((ref) {
  final dio = ref.watch(dioProvider);
  return CrewRepository(dio);
});

class CrewListState {
  final bool isLoading;
  final List<CrewMember> members;
  final String? errorMessage;
  final String? selectedRoleFilter;

  const CrewListState({
    this.isLoading = false,
    this.members = const [],
    this.errorMessage,
    this.selectedRoleFilter,
  });

  CrewListState copyWith({
    bool? isLoading,
    List<CrewMember>? members,
    String? errorMessage,
    String? selectedRoleFilter,
  }) {
    return CrewListState(
      isLoading: isLoading ?? this.isLoading,
      members: members ?? this.members,
      errorMessage: errorMessage,
      selectedRoleFilter: selectedRoleFilter ?? this.selectedRoleFilter,
    );
  }
}

class CrewListNotifier extends StateNotifier<CrewListState> {
  final ICrewRepository _repository;

  CrewListNotifier(this._repository) : super(const CrewListState()) {
    loadMembers();
  }

  Future<void> loadMembers() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final list = await _repository.getAllCrewMembers();
      state = state.copyWith(isLoading: false, members: list);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  void filterByRole(String? roleLabel) {
    state = state.copyWith(selectedRoleFilter: roleLabel);
  }

  Future<bool> addMember(CrewMember member) async {
    try {
      final created = await _repository.createCrewMember(member);
      state = state.copyWith(members: [...state.members, created]);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> updateMember(CrewMember member) async {
    try {
      final updated = await _repository.updateCrewMember(member);
      final list = state.members.map((m) => m.id == updated.id ? updated : m).toList();
      state = state.copyWith(members: list);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> deleteMember(String id) async {
    try {
      await _repository.deleteCrewMember(id);
      final list = state.members.where((m) => m.id != id).toList();
      state = state.copyWith(members: list);
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }
}

final crewListNotifierProvider = StateNotifierProvider<CrewListNotifier, CrewListState>((ref) {
  final repo = ref.watch(crewRepositoryProvider);
  return CrewListNotifier(repo);
});

// Ambulance Crew State
final selectedAmbulanceIdProvider = StateProvider<String>((ref) => 'amb-101');

final ambulanceCrewProvider = FutureProvider.family<AmbulanceCrew, String>((ref, ambulanceId) async {
  final repo = ref.watch(crewRepositoryProvider);
  return repo.getAmbulanceCrew(ambulanceId);
});
