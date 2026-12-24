import 'package:flutter/foundation.dart';

@immutable
class StaffMember {
  const StaffMember({
    required this.id,
    required this.fullName,
    required this.email,
    required this.role,
    required this.isActive,
    this.phone,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final String role;
  final bool isActive;
  final DateTime? createdAt;

  String get roleLabel => role == 'RESPONDER' ? 'Régulateur' : 'Équipe Ambulance';

  factory StaffMember.fromJson(Map<String, Object?> json) => StaffMember(
        id: json['id']!.toString(),
        fullName: json['fullName']! as String,
        email: json['email']! as String,
        phone: json['phone'] as String?,
        role: json['role']! as String,
        isActive: (json['isActive'] as bool?) ?? true,
        createdAt: DateTime.tryParse((json['createdAt'] as String?) ?? ''),
      );
}
