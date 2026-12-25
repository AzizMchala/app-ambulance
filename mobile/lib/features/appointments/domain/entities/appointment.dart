import 'package:flutter/foundation.dart';

import 'appointment_status.dart';

@immutable
class Appointment {
  const Appointment({
    required this.id,
    required this.hospitalId,
    required this.hospitalName,
    required this.department,
    required this.appointmentDate,
    required this.timeSlot,
    required this.reason,
    this.additionalInfo,
    required this.status,
    this.decisionMessage,
    this.qrToken,
    this.checkedIn = false,
    this.checkedInAt,
    required this.createdAt,
    required this.updatedAt,
    this.patientName,
  });

  final int id;
  final int hospitalId;
  final String hospitalName;
  final String department;
  final DateTime appointmentDate;
  final String timeSlot;
  final String reason;
  final String? additionalInfo;
  final AppointmentStatus status;
  final String? decisionMessage;
  final String? qrToken;
  final bool checkedIn;
  final DateTime? checkedInAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Présent seulement dans les réponses destinées à l'hôpital.
  final String? patientName;

  bool get isEditable => status.isEditable;
  bool get isCancellable => status.isCancellable;

  Appointment copyWith({
    int? id,
    int? hospitalId,
    String? hospitalName,
    String? department,
    DateTime? appointmentDate,
    String? timeSlot,
    String? reason,
    String? additionalInfo,
    AppointmentStatus? status,
    String? decisionMessage,
    String? qrToken,
    bool? checkedIn,
    DateTime? checkedInAt,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? patientName,
  }) {
    return Appointment(
      id: id ?? this.id,
      hospitalId: hospitalId ?? this.hospitalId,
      hospitalName: hospitalName ?? this.hospitalName,
      department: department ?? this.department,
      appointmentDate: appointmentDate ?? this.appointmentDate,
      timeSlot: timeSlot ?? this.timeSlot,
      reason: reason ?? this.reason,
      additionalInfo: additionalInfo ?? this.additionalInfo,
      status: status ?? this.status,
      decisionMessage: decisionMessage ?? this.decisionMessage,
      qrToken: qrToken ?? this.qrToken,
      checkedIn: checkedIn ?? this.checkedIn,
      checkedInAt: checkedInAt ?? this.checkedInAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      patientName: patientName ?? this.patientName,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Appointment &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          hospitalId == other.hospitalId &&
          appointmentDate == other.appointmentDate &&
          timeSlot == other.timeSlot &&
          status == other.status;

  @override
  int get hashCode => Object.hash(id, hospitalId, appointmentDate, timeSlot, status);
}
