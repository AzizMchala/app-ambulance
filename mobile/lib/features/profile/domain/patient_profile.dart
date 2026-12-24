import 'package:flutter/foundation.dart';

import '../../../l10n/app_localizations.dart';

enum Gender {
  female('FEMALE'),
  male('MALE'),
  other('OTHER');

  const Gender(this.wire);
  final String wire;

  static Gender? fromWire(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in values) {
      if (value.wire == raw) return value;
    }
    return null;
  }

  String label(AppLocalizations l) => switch (this) {
    Gender.female => l.profileGenderFemale,
    Gender.male => l.profileGenderMale,
    Gender.other => l.profileGenderOther,
  };
}

enum BloodType {
  aPos('A+'),
  aNeg('A-'),
  bPos('B+'),
  bNeg('B-'),
  abPos('AB+'),
  abNeg('AB-'),
  oPos('O+'),
  oNeg('O-');

  const BloodType(this.label);
  final String label;

  static BloodType? fromWire(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final value in values) {
      if (value.label == raw) return value;
    }
    return null;
  }
}

@immutable
class PatientProfile {
  const PatientProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.avatarUrl,
    this.dateOfBirth,
    this.gender,
    this.address,
    this.city,
    this.bloodType,
    this.allergies,
    this.medicalNotes,
    this.updatedAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String? avatarUrl;
  final DateTime? dateOfBirth;
  final Gender? gender;
  final String? address;
  final String? city;
  final BloodType? bloodType;
  final String? allergies;
  final String? medicalNotes;
  final DateTime? updatedAt;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get firstName {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    return parts.isEmpty || parts.first.isEmpty ? fullName : parts.first;
  }

  bool get hasAllergies => allergies != null && allergies!.trim().isNotEmpty;

  int completionPercent({required bool hasPrimaryContact}) {
    final checks = <bool>[
      phone != null && phone!.trim().isNotEmpty,
      dateOfBirth != null,
      bloodType != null,
      city != null && city!.trim().isNotEmpty,
      hasPrimaryContact,
    ];
    final filled = checks.where((c) => c).length;
    return ((filled / checks.length) * 100).round();
  }

  factory PatientProfile.fromJson(Map<String, Object?> json) {
    final dobRaw = json['dateOfBirth'] as String?;
    final updatedRaw = json['updatedAt'] as String?;
    return PatientProfile(
      id: json['id']!.toString(),
      fullName: json['fullName']! as String,
      email: json['email']! as String,
      phone: json['phone'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      dateOfBirth: dobRaw == null ? null : DateTime.parse(dobRaw),
      gender: Gender.fromWire(json['gender'] as String?),
      address: json['address'] as String?,
      city: json['city'] as String?,
      bloodType: BloodType.fromWire(json['bloodType'] as String?),
      allergies: json['allergies'] as String?,
      medicalNotes: json['medicalNotes'] as String?,
      updatedAt: updatedRaw == null ? null : DateTime.parse(updatedRaw).toLocal(),
    );
  }
}

@immutable
class UpdateProfileInput {
  const UpdateProfileInput({
    required this.fullName,
    this.phone,
    this.dateOfBirth,
    this.gender,
    this.address,
    this.city,
    this.bloodType,
    this.allergies,
    this.medicalNotes,
  });

  final String fullName;
  final String? phone;
  final DateTime? dateOfBirth;
  final Gender? gender;
  final String? address;
  final String? city;
  final BloodType? bloodType;
  final String? allergies;
  final String? medicalNotes;
}

@immutable
class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.isPrimary,
    required this.createdAt,
    this.relationship,
  });

  final String id;
  final String fullName;
  final String? relationship;
  final String phone;
  final bool isPrimary;
  final DateTime createdAt;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory EmergencyContact.fromJson(Map<String, Object?> json) => EmergencyContact(
    id: json['id']!.toString(),
    fullName: json['fullName']! as String,
    relationship: json['relationship'] as String?,
    phone: json['phone']! as String,
    isPrimary: json['isPrimary']! as bool,
    createdAt: DateTime.parse(json['createdAt']! as String).toLocal(),
  );
}

@immutable
class EmergencyContactInput {
  const EmergencyContactInput({
    required this.fullName,
    required this.phone,
    required this.isPrimary,
    this.relationship,
  });

  final String fullName;
  final String? relationship;
  final String phone;
  final bool isPrimary;
}
