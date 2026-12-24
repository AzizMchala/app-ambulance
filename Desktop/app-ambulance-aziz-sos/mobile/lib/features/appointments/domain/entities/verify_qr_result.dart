import 'package:flutter/foundation.dart';

import 'appointment_status.dart';

@immutable
class VerifyQrResult {
  const VerifyQrResult({
    required this.id,
    required this.patientName,
    required this.hospitalId,
    required this.hospitalName,
    required this.department,
    required this.appointmentDate,
    required this.timeSlot,
    required this.reason,
    required this.status,
    required this.checkedIn,
    this.checkedInAt,
  });

  final int id;
  final String patientName;
  final int hospitalId;
  final String hospitalName;
  final String department;
  final DateTime appointmentDate;
  final String timeSlot;
  final String reason;
  final AppointmentStatus status;
  final bool checkedIn;
  final DateTime? checkedInAt;
}
