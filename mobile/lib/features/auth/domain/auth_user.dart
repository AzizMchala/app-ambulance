import 'package:flutter/foundation.dart';

/// Utilisateur authentifié, renvoyé par `/api/auth/me`, `/api/auth/login` et `/api/auth/register`.
@immutable
class AuthUser {
  const AuthUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String? avatarUrl;
  final String role;

  bool get isPatient => role == 'PATIENT';
  bool get isResponder => role == 'RESPONDER';
  bool get isParamedic => role == 'PARAMEDIC';
  bool get isAdmin => role == 'ADMIN';
  bool get isStaff => role == 'RESPONDER' || role == 'PARAMEDIC';

  String get homePath {
    if (isAdmin) return '/admin';
    if (isStaff) return '/staff';
    return '/profile';
  }

  String get roleLabel {
    return switch (role) {
      'ADMIN' => 'Administrateur',
      'RESPONDER' => 'Régulateur SAMU',
      'PARAMEDIC' => 'Équipe Ambulance',
      _ => 'Patient',
    };
  }

  String get firstName => fullName.trim().split(RegExp(r'\s+')).first;

  factory AuthUser.fromJson(Map<String, Object?> json) => AuthUser(
    id: json['id']!.toString(),
    fullName: json['fullName']! as String,
    email: json['email']! as String,
    phone: json['phone'] as String?,
    avatarUrl: json['avatarUrl'] as String?,
    role: json['role']! as String,
  );
}
