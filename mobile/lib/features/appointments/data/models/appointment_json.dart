import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_draft.dart';
import '../../domain/entities/appointment_status.dart';
import '../../domain/entities/appointment_time_slot.dart';
import '../../domain/entities/verify_qr_result.dart';

abstract class AppointmentJson {
  static Appointment fromJson(Map<String, Object?> json) {
    return Appointment(
      id: (json['id']! as num).toInt(),
      hospitalId: (json['hospitalId']! as num).toInt(),
      hospitalName: json['hospitalName']! as String,
      department: json['department']! as String,
      appointmentDate: DateTime.parse(json['appointmentDate']! as String).toLocal(),
      timeSlot: json['timeSlot']! as String,
      reason: json['reason']! as String,
      additionalInfo: json['additionalInfo'] as String?,
      status: AppointmentStatus.fromJson(json['status']! as String),
      decisionMessage: json['decisionMessage'] as String?,
      qrToken: json['qrToken'] as String?,
      checkedIn: json['checkedIn'] as bool? ?? false,
      checkedInAt: json['checkedInAt'] != null
          ? DateTime.parse(json['checkedInAt']! as String).toLocal()
          : null,
      createdAt: DateTime.parse(json['createdAt']! as String).toLocal(),
      updatedAt: DateTime.parse(json['updatedAt']! as String).toLocal(),
      patientName: json['patientName'] as String?,
    );
  }

  static VerifyQrResult verifyQrResultFromJson(Map<String, Object?> json) {
    return VerifyQrResult(
      id: (json['id']! as num).toInt(),
      patientName: json['patientName'] as String? ?? 'Patient',
      hospitalId: (json['hospitalId']! as num).toInt(),
      hospitalName: json['hospitalName']! as String,
      department: json['department']! as String,
      appointmentDate: DateTime.parse(json['appointmentDate']! as String).toLocal(),
      timeSlot: json['timeSlot']! as String,
      reason: json['reason']! as String,
      status: AppointmentStatus.fromJson(json['status']! as String),
      checkedIn: json['checkedIn'] as bool? ?? false,
      checkedInAt: json['checkedInAt'] != null
          ? DateTime.parse(json['checkedInAt']! as String).toLocal()
          : null,
    );
  }

  static Map<String, Object?> draftToJson(AppointmentDraft draft) {
    return {
      'hospitalId': draft.hospitalId,
      'hospitalName': draft.hospitalName,
      'department': draft.department,
      'appointmentDate': draft.appointmentDate.toIso8601String().split('T').first,
      'timeSlot': draft.timeSlot,
      'reason': draft.reason,
      if (draft.additionalInfo != null && draft.additionalInfo!.isNotEmpty)
        'additionalInfo': draft.additionalInfo,
    };
  }

  static AppointmentTimeSlot timeSlotFromJson(Map<String, Object?> json) {
    return AppointmentTimeSlot(
      slot: json['slot']! as String,
      isAvailable: json['isAvailable'] as bool? ?? true,
    );
  }
}
