import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import '../../../../shared/widgets/status_pill.dart';

enum ModificationStatus {
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED');

  const ModificationStatus(this.jsonValue);

  final String jsonValue;

  static ModificationStatus fromJson(String value) {
    return ModificationStatus.values.firstWhere(
      (s) => s.jsonValue.toUpperCase() == value.toUpperCase(),
      orElse: () => ModificationStatus.pending,
    );
  }

  StatusTone get tone => switch (this) {
        ModificationStatus.pending => StatusTone.warning,  // Orange
        ModificationStatus.approved => StatusTone.success, // Vert
        ModificationStatus.rejected => StatusTone.danger,  // Rouge
      };

  String get label => switch (this) {
        ModificationStatus.pending => 'En attente',
        ModificationStatus.approved => 'Approuvée',
        ModificationStatus.rejected => 'Refusée',
      };

  IconData get icon => switch (this) {
        ModificationStatus.pending => PhosphorIconsLight.clock,
        ModificationStatus.approved => PhosphorIconsLight.checkCircle,
        ModificationStatus.rejected => PhosphorIconsLight.xCircle,
      };

  bool get isPending => this == ModificationStatus.pending;
}

@immutable
class AppointmentModificationRequest {
  const AppointmentModificationRequest({
    required this.id,
    required this.appointmentId,
    required this.patientId,
    required this.hospitalId,
    required this.hospitalName,
    required this.oldDate,
    required this.oldTimeSlot,
    required this.oldReason,
    required this.newDate,
    required this.newTimeSlot,
    required this.newReason,
    this.patientMessage,
    required this.status,
    this.hospitalResponse,
    required this.createdAt,
    this.reviewedAt,
  });

  final int id;
  final int appointmentId;
  final int patientId;
  final int hospitalId;
  final String hospitalName;
  final DateTime oldDate;
  final String oldTimeSlot;
  final String oldReason;
  final DateTime newDate;
  final String newTimeSlot;
  final String newReason;
  final String? patientMessage;
  final ModificationStatus status;
  final String? hospitalResponse;
  final DateTime createdAt;
  final DateTime? reviewedAt;

  AppointmentModificationRequest copyWith({
    int? id,
    int? appointmentId,
    int? patientId,
    int? hospitalId,
    String? hospitalName,
    DateTime? oldDate,
    String? oldTimeSlot,
    String? oldReason,
    DateTime? newDate,
    String? newTimeSlot,
    String? newReason,
    String? patientMessage,
    ModificationStatus? status,
    String? hospitalResponse,
    DateTime? createdAt,
    DateTime? reviewedAt,
  }) {
    return AppointmentModificationRequest(
      id: id ?? this.id,
      appointmentId: appointmentId ?? this.appointmentId,
      patientId: patientId ?? this.patientId,
      hospitalId: hospitalId ?? this.hospitalId,
      hospitalName: hospitalName ?? this.hospitalName,
      oldDate: oldDate ?? this.oldDate,
      oldTimeSlot: oldTimeSlot ?? this.oldTimeSlot,
      oldReason: oldReason ?? this.oldReason,
      newDate: newDate ?? this.newDate,
      newTimeSlot: newTimeSlot ?? this.newTimeSlot,
      newReason: newReason ?? this.newReason,
      patientMessage: patientMessage ?? this.patientMessage,
      status: status ?? this.status,
      hospitalResponse: hospitalResponse ?? this.hospitalResponse,
      createdAt: createdAt ?? this.createdAt,
      reviewedAt: reviewedAt ?? this.reviewedAt,
    );
  }
}
