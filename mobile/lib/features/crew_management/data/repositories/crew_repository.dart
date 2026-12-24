import 'package:dio/dio.dart';
import 'package:projet/core/errors/app_failure.dart';
import '../../domain/models/crew_member.dart';
import '../../domain/models/ambulance_crew.dart';

abstract class ICrewRepository {
  Future<List<CrewMember>> getAllCrewMembers();
  Future<List<CrewMember>> getUnassignedMembers();
  Future<CrewMember> getCrewMemberById(String id);
  Future<CrewMember> createCrewMember(CrewMember member);
  Future<CrewMember> updateCrewMember(CrewMember member);
  Future<void> deleteCrewMember(String id);
  Future<AmbulanceCrew> getAmbulanceCrew(String ambulanceId);
  Future<AmbulanceCrew> assignCrewToAmbulance(String ambulanceId, List<String> memberIds);
  Future<void> removeMemberFromAmbulance(String ambulanceId, String memberId);
}

class CrewRepository implements ICrewRepository {
  final Dio dio;

  // Initial mock database for offline / instant UI execution
  final List<CrewMember> _mockMembers = [
    const CrewMember(
      id: 'cm-001',
      firstName: 'Jean',
      lastName: 'Dupont',
      role: CrewRole.chauffeur,
      phone: '+33 6 12 34 56 78',
      email: 'j.dupont@ambulance.fr',
      qualification: 'Permis C1 + Formation Conduite Urgence',
      active: true,
      assignedAmbulanceId: 'amb-101',
      assignedAmbulanceRegistration: 'AMB-101-FR',
    ),
    const CrewMember(
      id: 'cm-002',
      firstName: 'Claire',
      lastName: 'Martin',
      role: CrewRole.ambulancier,
      phone: '+33 6 98 76 54 32',
      email: 'c.martin@ambulance.fr',
      qualification: 'Diplôme d\'État d\'Ambulancier (DEA)',
      active: true,
      assignedAmbulanceId: 'amb-101',
      assignedAmbulanceRegistration: 'AMB-101-FR',
    ),
    const CrewMember(
      id: 'cm-003',
      firstName: 'Dr. Marc',
      lastName: 'Lemoine',
      role: CrewRole.medecin,
      phone: '+33 6 44 55 66 77',
      email: 'm.lemoine@samu.fr',
      qualification: 'Médecin Urgentiste SAMU',
      active: true,
      assignedAmbulanceId: 'amb-101',
      assignedAmbulanceRegistration: 'AMB-101-FR',
    ),
    const CrewMember(
      id: 'cm-004',
      firstName: 'Sophie',
      lastName: 'Bernard',
      role: CrewRole.infirmier,
      phone: '+33 6 11 22 33 44',
      email: 's.bernard@hopital.fr',
      qualification: 'Infirmière Anesthésiste (IADE)',
      active: true,
    ),
    const CrewMember(
      id: 'cm-005',
      firstName: 'Antoine',
      lastName: 'Moreau',
      role: CrewRole.chauffeur,
      phone: '+33 6 77 88 99 00',
      email: 'a.moreau@ambulance.fr',
      qualification: 'Permis Ambulance certifié',
      active: true,
    ),
  ];

  CrewRepository(this.dio);

  @override
  Future<List<CrewMember>> getAllCrewMembers() async {
    try {
      final response = await dio.get('/crew-members');
      final list = response.data as List;
      return list.map((json) => CrewMember.fromJson(json)).toList();
    } catch (_) {
      // Fallback mock
      return List.unmodifiable(_mockMembers.where((m) => m.active));
    }
  }

  @override
  Future<List<CrewMember>> getUnassignedMembers() async {
    try {
      final response = await dio.get('/crew-members/unassigned');
      final list = response.data as List;
      return list.map((json) => CrewMember.fromJson(json)).toList();
    } catch (_) {
      return List.unmodifiable(_mockMembers.where((m) => m.active && m.assignedAmbulanceId == null));
    }
  }

  @override
  Future<CrewMember> getCrewMemberById(String id) async {
    try {
      final response = await dio.get('/crew-members/$id');
      return CrewMember.fromJson(response.data);
    } catch (_) {
      return _mockMembers.firstWhere(
        (m) => m.id == id,
        orElse: () => throw const AppFailure("Membre d'équipe non trouvé"),
      );
    }
  }

  @override
  Future<CrewMember> createCrewMember(CrewMember member) async {
    try {
      final response = await dio.post('/crew-members', data: member.toJson());
      return CrewMember.fromJson(response.data);
    } catch (_) {
      final newMember = member.copyWith(id: 'cm-${DateTime.now().millisecondsSinceEpoch}');
      _mockMembers.add(newMember);
      return newMember;
    }
  }

  @override
  Future<CrewMember> updateCrewMember(CrewMember member) async {
    try {
      final response = await dio.put('/crew-members/${member.id}', data: member.toJson());
      return CrewMember.fromJson(response.data);
    } catch (_) {
      final idx = _mockMembers.indexWhere((m) => m.id == member.id);
      if (idx != -1) {
        _mockMembers[idx] = member;
      }
      return member;
    }
  }

  @override
  Future<void> deleteCrewMember(String id) async {
    try {
      await dio.delete('/crew-members/$id');
    } catch (_) {
      _mockMembers.removeWhere((m) => m.id == id);
    }
  }

  @override
  Future<AmbulanceCrew> getAmbulanceCrew(String ambulanceId) async {
    try {
      final response = await dio.get('/ambulances/$ambulanceId/crew');
      return AmbulanceCrew.fromJson(response.data);
    } catch (_) {
      final assigned = _mockMembers.where((m) => m.assignedAmbulanceId == ambulanceId).toList();
      final roles = assigned.map((m) => m.role.label).toSet().join(' + ');

      return AmbulanceCrew(
        ambulanceId: ambulanceId,
        ambulanceRegistration: 'AMB-101-FR',
        ambulanceLabel: 'Ambulance de Réanimation U-01',
        hasAssignedTeam: assigned.isNotEmpty,
        teamCount: assigned.length,
        compositionSummary: roles.isEmpty ? 'Aucune équipe assignée' : roles,
        members: assigned,
      );
    }
  }

  @override
  Future<AmbulanceCrew> assignCrewToAmbulance(String ambulanceId, List<String> memberIds) async {
    try {
      final response = await dio.post(
        '/ambulances/$ambulanceId/crew',
        data: {'memberIds': memberIds},
      );
      return AmbulanceCrew.fromJson(response.data);
    } catch (_) {
      for (var i = 0; i < _mockMembers.length; i++) {
        if (_mockMembers[i].assignedAmbulanceId == ambulanceId) {
          _mockMembers[i] = _mockMembers[i].copyWith(clearAmbulance: true);
        }
      }
      for (var i = 0; i < _mockMembers.length; i++) {
        if (memberIds.contains(_mockMembers[i].id)) {
          _mockMembers[i] = _mockMembers[i].copyWith(
            assignedAmbulanceId: ambulanceId,
            assignedAmbulanceRegistration: 'AMB-101-FR',
          );
        }
      }
      return getAmbulanceCrew(ambulanceId);
    }
  }

  @override
  Future<void> removeMemberFromAmbulance(String ambulanceId, String memberId) async {
    try {
      await dio.delete('/ambulances/$ambulanceId/crew/$memberId');
    } catch (_) {
      final idx = _mockMembers.indexWhere((m) => m.id == memberId);
      if (idx != -1) {
        _mockMembers[idx] = _mockMembers[idx].copyWith(clearAmbulance: true);
      }
    }
  }
}
