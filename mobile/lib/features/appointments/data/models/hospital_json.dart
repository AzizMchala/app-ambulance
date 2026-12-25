import '../../domain/entities/hospital.dart';

abstract class HospitalJson {
  static Hospital fromJson(Map<String, Object?> json) {
    final rawDays = json['availableDays'];
    final days = rawDays is List
        ? rawDays.map((e) => (e as num).toInt()).toList()
        : const [1, 2, 3, 4, 5];

    return Hospital(
      id: (json['id']! as num).toInt(),
      name: json['name']! as String,
      address: json['address']! as String,
      city: json['city']! as String,
      phone: json['phone'] as String?,
      department: json['department']! as String,
      availableDays: days,
      workingHoursStart: json['workingHoursStart'] as String? ?? '08:00',
      workingHoursEnd: json['workingHoursEnd'] as String? ?? '17:00',
      slotDurationMinutes: (json['slotDurationMinutes'] as num?)?.toInt() ?? 30,
    );
  }

  static Map<String, Object?> toJson(Hospital hospital) {
    return {
      'id': hospital.id,
      'name': hospital.name,
      'address': hospital.address,
      'city': hospital.city,
      'phone': hospital.phone,
      'department': hospital.department,
      'availableDays': hospital.availableDays,
    };
  }
}
