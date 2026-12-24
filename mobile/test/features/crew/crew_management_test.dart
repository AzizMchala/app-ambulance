import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:projet/features/crew_management/data/repositories/crew_repository.dart';
import 'package:projet/features/crew_management/domain/models/crew_member.dart';

void main() {
  group('Crew Management Tests', () {
    late CrewRepository repository;

    setUp(() {
      repository = CrewRepository(Dio());
    });

    test('getAllCrewMembers returns non-empty list of crew members', () async {
      final members = await repository.getAllCrewMembers();
      expect(members, isNotEmpty);
      expect(members.first.firstName, equals('Jean'));
    });

    test('CrewRole fromString parses French and English role strings correctly', () {
      expect(CrewRole.fromString('CHAUFFEUR'), equals(CrewRole.chauffeur));
      expect(CrewRole.fromString('Ambulancier'), equals(CrewRole.ambulancier));
      expect(CrewRole.fromString('Infirmier'), equals(CrewRole.infirmier));
      expect(CrewRole.fromString('MEDECIN'), equals(CrewRole.medecin));
    });

    test('assignCrewToAmbulance updates assigned members list', () async {
      final updated = await repository.assignCrewToAmbulance('amb-101', ['cm-001', 'cm-002']);
      expect(updated.hasAssignedTeam, isTrue);
      expect(updated.teamCount, equals(2));
    });

    test('createCrewMember adds new member with active status', () async {
      const newMember = CrewMember(
        id: 'cm-999',
        firstName: 'Paul',
        lastName: 'Durand',
        role: CrewRole.infirmier,
        active: true,
      );

      final created = await repository.createCrewMember(newMember);
      expect(created.firstName, equals('Paul'));
      expect(created.role, equals(CrewRole.infirmier));
    });
  });
}
