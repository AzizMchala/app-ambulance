import '../../domain/entities/appointment_modification_request.dart';

abstract class AppointmentModificationJson {
  static AppointmentModificationRequest fromJson(Map<String, Object?> json) {
    return AppointmentModificationRequest(
      id: (json['id']! as num).toInt(),
      appointmentId: (json['appointmentId']! as num).toInt(),
      patientId: (json['patientId']! as num).toInt(),
      hospitalId: (json['hospitalId']! as num).toInt(),
      hospitalName: json['hospitalName']! as String,
      oldDate: DateTime.parse(json['oldDate']! as String).toLocal(),
      oldTimeSlot: json['oldTimeSlot']! as String,
      oldReason: json['oldReason']! as String,
      newDate: DateTime.parse(json['newDate']! as String).toLocal(),
      newTimeSlot: json['newTimeSlot']! as String,
      newReason: json['newReason']! as String,
      patientMessage: json['patientMessage'] as String?,
      status: ModificationStatus.fromJson(json['status']! as String),
      hospitalResponse: json['hospitalResponse'] as String?,
      createdAt: DateTime.parse(json['createdAt']! as String).toLocal(),
      patientName: json['patientName'] as String?,
      reviewedAt: json['reviewedAt'] != null
          ? DateTime.parse(json['reviewedAt']! as String).toLocal()
          : null,
    );
  }

  static Map<String, Object?> createRequestToJson({
    required DateTime newDate,
    required String newTimeSlot,
    required String newReason,
    String? patientMessage,
  }) {
    return {
      'newDate': newDate.toIso8601String().split('T').first,
      'newTimeSlot': newTimeSlot,
      'newReason': newReason,
      if (patientMessage != null && patientMessage.isNotEmpty)
        'patientMessage': patientMessage,
    };
  }

  static Map<String, Object?> reviewToJson({
    required bool approved,
    String? hospitalResponse,
  }) {
    return {
      'approved': approved,
      if (hospitalResponse != null && hospitalResponse.isNotEmpty)
        'hospitalResponse': hospitalResponse,
    };
  }
}
