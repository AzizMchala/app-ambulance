import 'package:flutter/foundation.dart';

@immutable
class AppointmentDraft {
  const AppointmentDraft({
    required this.hospitalId,
    required this.hospitalName,
    required this.department,
    required this.appointmentDate,
    required this.timeSlot,
    required this.reason,
    this.additionalInfo,
  });

  final int hospitalId;
  final String hospitalName;
  final String department;
  final DateTime appointmentDate;
  final String timeSlot;
  final String reason;
  final String? additionalInfo;

  AppointmentDraft copyWith({
    int? hospitalId,
    String? hospitalName,
    String? department,
    DateTime? appointmentDate,
    String? timeSlot,
    String? reason,
    String? additionalInfo,
  }) {
    return AppointmentDraft(
      hospitalId: hospitalId ?? this.hospitalId,
      hospitalName: hospitalName ?? this.hospitalName,
      department: department ?? this.department,
      appointmentDate: appointmentDate ?? this.appointmentDate,
      timeSlot: timeSlot ?? this.timeSlot,
      reason: reason ?? this.reason,
      additionalInfo: additionalInfo ?? this.additionalInfo,
    );
  }
}
