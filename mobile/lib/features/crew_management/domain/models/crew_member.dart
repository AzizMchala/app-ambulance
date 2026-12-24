enum CrewRole {
  chauffeur("Chauffeur"),
  ambulancier("Ambulancier"),
  infirmier("Infirmier"),
  medecin("Médecin");

  final String label;
  const CrewRole(this.label);

  static CrewRole fromString(String val) {
    switch (val.toUpperCase()) {
      case 'CHAUFFEUR':
      case 'DRIVER':
        return CrewRole.chauffeur;
      case 'AMBULANCIER':
      case 'PARAMEDIC':
        return CrewRole.ambulancier;
      case 'INFIRMIER':
      case 'NURSE':
        return CrewRole.infirmier;
      case 'MEDECIN':
      case 'DOCTOR':
        return CrewRole.medecin;
      default:
        return CrewRole.ambulancier;
    }
  }

  String toServerString() {
    switch (this) {
      case CrewRole.chauffeur:
        return 'CHAUFFEUR';
      case CrewRole.ambulancier:
        return 'AMBULANCIER';
      case CrewRole.infirmier:
        return 'INFIRMIER';
      case CrewRole.medecin:
        return 'MEDECIN';
    }
  }
}

class CrewMember {
  final String id;
  final String firstName;
  final String lastName;
  final CrewRole role;
  final String? phone;
  final String? email;
  final String? qualification;
  final bool active;
  final String? assignedAmbulanceId;
  final String? assignedAmbulanceRegistration;

  const CrewMember({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.phone,
    this.email,
    this.qualification,
    this.active = true,
    this.assignedAmbulanceId,
    this.assignedAmbulanceRegistration,
  });

  String get fullName => '$firstName $lastName';

  factory CrewMember.fromJson(Map<String, dynamic> json) {
    return CrewMember(
      id: json['id'] ?? '',
      firstName: json['firstName'] ?? '',
      lastName: json['lastName'] ?? '',
      role: json['role'] != null ? CrewRole.fromString(json['role'].toString()) : CrewRole.ambulancier,
      phone: json['phone'],
      email: json['email'],
      qualification: json['qualification'],
      active: json['active'] ?? true,
      assignedAmbulanceId: json['assignedAmbulanceId'],
      assignedAmbulanceRegistration: json['assignedAmbulanceRegistration'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'firstName': firstName,
      'lastName': lastName,
      'role': role.toServerString(),
      'phone': phone,
      'email': email,
      'qualification': qualification,
      'active': active,
      'assignedAmbulanceId': assignedAmbulanceId,
    };
  }

  CrewMember copyWith({
    String? id,
    String? firstName,
    String? lastName,
    CrewRole? role,
    String? phone,
    String? email,
    String? qualification,
    bool? active,
    bool clearAmbulance = false,
    String? assignedAmbulanceId,
    String? assignedAmbulanceRegistration,
  }) {
    return CrewMember(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      qualification: qualification ?? this.qualification,
      active: active ?? this.active,
      assignedAmbulanceId: clearAmbulance ? null : (assignedAmbulanceId ?? this.assignedAmbulanceId),
      assignedAmbulanceRegistration: clearAmbulance ? null : (assignedAmbulanceRegistration ?? this.assignedAmbulanceRegistration),
    );
  }
}
