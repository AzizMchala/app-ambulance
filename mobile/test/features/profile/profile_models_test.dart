import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/core/utils/formatters.dart';
import 'package:urgences_medicales/features/profile/domain/patient_profile.dart';

void main() {
  test('PatientProfile.fromJson lit les champs médicaux et calcule la complétude', () {
    final profile = PatientProfile.fromJson({
      'id': '65f1a2b3c4d5e6f708091001',
      'fullName': 'Elyes Ben Moussa',
      'email': 'elyes@test.tn',
      'phone': '+216 22 111 222',
      'dateOfBirth': '1998-05-14',
      'gender': 'MALE',
      'address': '10 Rue de Carthage',
      'city': 'Tunis',
      'bloodType': 'O+',
      'allergies': 'Pénicilline',
      'medicalNotes': 'Ras',
      'updatedAt': '2026-12-08T20:00:00Z',
    });

    expect(profile.initials, 'EM');
    expect(profile.firstName, 'Elyes');
    expect(profile.gender, Gender.male);
    expect(profile.bloodType, BloodType.oPos);
    expect(profile.hasAllergies, isTrue);
    expect(profile.completionPercent(hasPrimaryContact: true), 100);
    expect(profile.completionPercent(hasPrimaryContact: false), 80);
  });

  test('PatientProfile.fromJson gère un profil médical vide (null)', () {
    final profile = PatientProfile.fromJson({
      'id': '65f1a2b3c4d5e6f708091002',
      'fullName': 'Amira',
      'email': 'amira@test.tn',
      'phone': null,
      'dateOfBirth': null,
      'gender': null,
      'address': null,
      'city': null,
      'bloodType': null,
      'allergies': null,
      'medicalNotes': null,
      'updatedAt': null,
    });

    expect(profile.bloodType, isNull);
    expect(profile.gender, isNull);
    expect(profile.hasAllergies, isFalse);
    expect(profile.completionPercent(hasPrimaryContact: false), 0);
  });

  test('Formatters.computeAge calcule l age exact', () {
    final dob = DateTime(1996, 12, 20);
    expect(Formatters.computeAge(dob, now: DateTime(2026, 12, 8)), 29);
    expect(Formatters.computeAge(dob, now: DateTime(2026, 12, 20)), 30);
  });
}
