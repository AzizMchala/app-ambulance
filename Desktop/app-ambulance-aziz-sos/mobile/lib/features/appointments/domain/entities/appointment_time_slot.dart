import 'package:flutter/foundation.dart';

@immutable
class AppointmentTimeSlot {
  const AppointmentTimeSlot({
    required this.slot,
    required this.isAvailable,
  });

  /// Ex. "08:30 - 09:00"
  final String slot;

  /// Disponibilité du créneau
  final bool isAvailable;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppointmentTimeSlot &&
          runtimeType == other.runtimeType &&
          slot == other.slot &&
          isAvailable == other.isAvailable;

  @override
  int get hashCode => Object.hash(slot, isAvailable);
}
