import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/crew_management/domain/crew.dart';
import 'package:urgences_medicales/features/crew_management/domain/map_orientation.dart';

void main() {
  test('un membre garde son ambulance entre la réponse du serveur et la mise à jour', () {
    final member = CrewMember.fromJson(const {
      'id': '7',
      'firstName': 'Sami',
      'lastName': 'Trabelsi',
      'role': 'INFIRMIER',
      'phone': null,
      'email': null,
      'qualification': 'Urgences',
      'assignedAmbulanceId': '3',
      'assignedAmbulanceRegistration': '200 TN 4512',
    });
    expect(member.role, CrewRole.nurse);
    expect(member.isAssigned, isTrue);
    expect(member.toJson(), containsPair('assignedAmbulanceId', '3'));
  });

  group('carte orientée au gyroscope', () {
    const flat = (x: 0.0, y: 0.0, z: 9.81);
    const second = Duration(seconds: 1);

    test('téléphone à plat, un quart de tour à gauche fait tourner la carte de 90°', () {
      final r = turnMap(0, gyro: (x: 0, y: 0, z: 1.5707963), gravity: flat, dt: second);
      expect(r, closeTo(90, .01));
    });

    test('incliner le téléphone sans tourner ne bouge pas la carte', () {
      expect(turnMap(40, gyro: (x: 2, y: 1, z: 0), gravity: flat, dt: second), closeTo(40, .01));
    });

    test('la rotation reste entre 0 et 360°', () {
      final r = turnMap(10, gyro: (x: 0, y: 0, z: -.5), gravity: flat, dt: second);
      expect(r, closeTo(341.35, .1));
    });

    test('sans pesanteur mesurée, la carte ne bouge pas', () {
      expect(turnMap(25, gyro: (x: 1, y: 1, z: 1), gravity: (x: 0, y: 0, z: 0), dt: second), 25);
    });

    test('cap et direction du patient', () {
      final east = bearing((lat: 36.8, lng: 10.18), (lat: 36.8, lng: 10.19));
      expect(east, closeTo(90, .1));
      expect(relativeDirection(east, 85), 'Droit devant');
      expect(relativeDirection(east, 0), 'Sur votre droite');
      expect(relativeDirection(east, 180), 'Sur votre gauche');
      expect(relativeDirection(east, 270), 'Derrière vous');
      expect(relativeDirection(5, 355), 'Droit devant');
    });
  });
}
