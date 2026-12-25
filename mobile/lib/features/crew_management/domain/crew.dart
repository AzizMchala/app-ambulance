import 'package:flutter/material.dart';

enum CrewRole {
  driver('CHAUFFEUR', 'Chauffeur', Icons.drive_eta_outlined),
  attendant('AMBULANCIER', 'Ambulancier', Icons.airport_shuttle_outlined),
  nurse('INFIRMIER', 'Infirmier', Icons.vaccines_outlined),
  doctor('MEDECIN', 'Médecin', Icons.medical_services_outlined);

  const CrewRole(this.code, this.label, this.icon);

  final String code;
  final String label;
  final IconData icon;

  static CrewRole fromCode(String code) => values.firstWhere((r) => r.code == code);
}

@immutable
class CrewMember {
  const CrewMember({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.phone,
    this.email,
    this.qualification,
    this.ambulanceId,
    this.ambulanceRegistration,
  });

  final String id;
  final String firstName;
  final String lastName;
  final CrewRole role;
  final String? phone;
  final String? email;
  final String? qualification;
  final String? ambulanceId;
  final String? ambulanceRegistration;

  String get fullName => '$firstName $lastName';
  bool get isAssigned => ambulanceId != null;

  factory CrewMember.fromJson(Map<String, Object?> json) => CrewMember(
    id: json['id']! as String,
    firstName: json['firstName']! as String,
    lastName: json['lastName']! as String,
    role: CrewRole.fromCode(json['role']! as String),
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    qualification: json['qualification'] as String?,
    ambulanceId: json['assignedAmbulanceId'] as String?,
    ambulanceRegistration: json['assignedAmbulanceRegistration'] as String?,
  );

  Map<String, Object?> toJson() => {
    'firstName': firstName,
    'lastName': lastName,
    'role': role.code,
    'phone': phone,
    'email': email,
    'qualification': qualification,
    'assignedAmbulanceId': ambulanceId,
  };
}

/// Ambulance du parc (E3) dont l'utilisateur compose l'équipe.
@immutable
class CrewAmbulance {
  const CrewAmbulance({required this.id, required this.label, required this.registration, required this.teamCount});

  final String id;
  final String label;
  final String registration;
  final int teamCount;

  factory CrewAmbulance.fromJson(Map<String, Object?> json) => CrewAmbulance(
    id: json['id']! as String,
    label: json['label']! as String,
    registration: json['registration']! as String,
    teamCount: json['teamCount']! as int,
  );
}
