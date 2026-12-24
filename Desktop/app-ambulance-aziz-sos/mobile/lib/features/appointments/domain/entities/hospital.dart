import 'package:flutter/foundation.dart';

@immutable
class Hospital {
  const Hospital({
    required this.id,
    required this.name,
    required this.address,
    required this.city,
    required this.phone,
    required this.department,
    this.availableDays = const [1, 2, 3, 4, 5],
  });

  final int id;
  final String name;
  final String address;
  final String city;
  final String phone;
  final String department;

  /// Jours de la semaine disponibles (1=Lundi, ..., 7=Dimanche).
  final List<int> availableDays;

  String get fullAddress => '$address, $city';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Hospital &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          department == other.department;

  @override
  int get hashCode => Object.hash(id, name, department);
}
