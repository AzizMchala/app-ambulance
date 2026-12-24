import 'package:dio/dio.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../shared/models/page_result.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_draft.dart';
import '../../domain/entities/appointment_filter_query.dart';
import '../../domain/entities/appointment_modification_request.dart';
import '../../domain/entities/appointment_status.dart';
import '../../domain/entities/appointment_time_slot.dart';
import '../../domain/entities/hospital.dart';
import '../../domain/entities/hospital_statistics.dart';
import '../../domain/entities/verify_qr_result.dart';
import '../models/appointment_json.dart';
import '../models/appointment_modification_json.dart';
import '../models/hospital_json.dart';
import '../models/hospital_statistics_json.dart';

abstract class AppointmentRemoteDataSource {
  Future<PageResult<Appointment>> list({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  });

  Future<PageResult<Appointment>> searchHospitalAppointments({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  });

  Future<Appointment> getById(int id);
  Future<Appointment> create(AppointmentDraft draft);
  Future<Appointment> update(int id, AppointmentDraft draft);
  Future<Appointment> cancel(int id);
  Future<Appointment> decideAppointment({
    required int appointmentId,
    required AppointmentStatus status,
    String? message,
  });
  Future<List<Hospital>> getHospitals();
  Future<List<AppointmentTimeSlot>> getAvailableSlots({
    required int hospitalId,
    String? department,
    required DateTime date,
  });

  Future<AppointmentModificationRequest> createModificationRequest({
    required int appointmentId,
    required DateTime newDate,
    required String newTimeSlot,
    required String newReason,
    String? patientMessage,
  });

  Future<PageResult<AppointmentModificationRequest>> getPatientModifications({
    int page = 0,
    int size = 20,
  });

  Future<PageResult<AppointmentModificationRequest>> getHospitalPendingModifications({
    int? hospitalId,
    int page = 0,
    int size = 20,
  });

  Future<AppointmentModificationRequest> reviewModificationRequest({
    required int requestId,
    required bool approved,
    String? hospitalResponse,
  });

  Future<HospitalStatistics> getHospitalStatistics({
    int? hospitalId,
    int? year,
  });

  Future<VerifyQrResult> verifyQrCode({
    required String token,
    int? staffHospitalId,
  });

  Future<VerifyQrResult> checkInAppointment({
    required int appointmentId,
    int? staffHospitalId,
  });

  Future<void> updateHospitalSchedule({
    required int hospitalId,
    required String workingHoursStart,
    required String workingHoursEnd,
    required int slotDurationMinutes,
    required String availableDays,
  });

  Future<void> blockSlot({
    required int hospitalId,
    String? department,
    required DateTime blockedDate,
    String? timeSlot,
    String? reason,
  });

  Future<void> unblockSlot(int id);
}

class AppointmentRemoteDataSourceImpl implements AppointmentRemoteDataSource {
  AppointmentRemoteDataSourceImpl(this.dio);

  final Dio dio;

  @override
  Future<PageResult<Appointment>> list({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final queryParams = filter?.toQueryParams(page: page, size: size) ??
          {'page': page, 'size': size};
      final response = await dio.get<Map<String, Object?>>(
        '/api/appointments',
        queryParameters: queryParams,
      );
      final data = response.data!;
      return PageResult.fromJson(data, AppointmentJson.fromJson);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<PageResult<Appointment>> searchHospitalAppointments({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final queryParams = filter?.toQueryParams(page: page, size: size) ??
          {'page': page, 'size': size};
      final response = await dio.get<Map<String, Object?>>(
        '/api/responder/appointments',
        queryParameters: queryParams,
      );
      final data = response.data!;
      return PageResult.fromJson(data, AppointmentJson.fromJson);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<Appointment> getById(int id) async {
    try {
      final response = await dio.get<Map<String, Object?>>('/api/appointments/$id');
      return AppointmentJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<Appointment> create(AppointmentDraft draft) async {
    try {
      final response = await dio.post<Map<String, Object?>>(
        '/api/appointments',
        data: AppointmentJson.draftToJson(draft),
      );
      return AppointmentJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<Appointment> update(int id, AppointmentDraft draft) async {
    try {
      final response = await dio.put<Map<String, Object?>>(
        '/api/appointments/$id',
        data: AppointmentJson.draftToJson(draft),
      );
      return AppointmentJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<Appointment> cancel(int id) async {
    try {
      final response = await dio.post<Map<String, Object?>>('/api/appointments/$id/cancel');
      return AppointmentJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<Appointment> decideAppointment({
    required int appointmentId,
    required AppointmentStatus status,
    String? message,
  }) async {
    try {
      final response = await dio.post<Map<String, Object?>>(
        '/api/responder/appointments/$appointmentId/decision',
        data: {
          'status': status.jsonValue,
          if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
        },
      );
      return AppointmentJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<List<Hospital>> getHospitals() async {
    try {
      final response = await dio.get<List<Object?>>('/api/hospitals');
      final list = response.data ?? const [];
      return list.map((item) => HospitalJson.fromJson(item as Map<String, Object?>)).toList();
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<List<AppointmentTimeSlot>> getAvailableSlots({
    required int hospitalId,
    String? department,
    required DateTime date,
  }) async {
    try {
      final dateStr = date.toIso8601String().split('T').first;
      final query = <String, Object?>{'date': dateStr};
      if (department != null && department.trim().isNotEmpty) {
        query['department'] = department.trim();
      }

      final response = await dio.get<List<Object?>>(
        '/api/hospitals/$hospitalId/slots',
        queryParameters: query,
      );
      final list = response.data ?? const [];
      return list.map((item) => AppointmentJson.timeSlotFromJson(item as Map<String, Object?>)).toList();
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<AppointmentModificationRequest> createModificationRequest({
    required int appointmentId,
    required DateTime newDate,
    required String newTimeSlot,
    required String newReason,
    String? patientMessage,
  }) async {
    try {
      final response = await dio.post<Map<String, Object?>>(
        '/api/appointments/$appointmentId/modifications',
        data: AppointmentModificationJson.createRequestToJson(
          newDate: newDate,
          newTimeSlot: newTimeSlot,
          newReason: newReason,
          patientMessage: patientMessage,
        ),
      );
      return AppointmentModificationJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<PageResult<AppointmentModificationRequest>> getPatientModifications({
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await dio.get<Map<String, Object?>>(
        '/api/appointments/modifications',
        queryParameters: {'page': page, 'size': size},
      );
      return PageResult.fromJson(response.data!, AppointmentModificationJson.fromJson);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<PageResult<AppointmentModificationRequest>> getHospitalPendingModifications({
    int? hospitalId,
    int page = 0,
    int size = 20,
  }) async {
    try {
      final query = <String, Object?>{'page': page, 'size': size};
      if (hospitalId != null) query['hospitalId'] = hospitalId;
      final response = await dio.get<Map<String, Object?>>(
        '/api/responder/appointments/modifications',
        queryParameters: query,
      );
      return PageResult.fromJson(response.data!, AppointmentModificationJson.fromJson);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<AppointmentModificationRequest> reviewModificationRequest({
    required int requestId,
    required bool approved,
    String? hospitalResponse,
  }) async {
    try {
      final response = await dio.post<Map<String, Object?>>(
        '/api/responder/appointments/modifications/$requestId/review',
        data: AppointmentModificationJson.reviewToJson(
          approved: approved,
          hospitalResponse: hospitalResponse,
        ),
      );
      return AppointmentModificationJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<HospitalStatistics> getHospitalStatistics({
    int? hospitalId,
    int? year,
  }) async {
    try {
      final query = <String, Object?>{};
      if (hospitalId != null) query['hospitalId'] = hospitalId;
      if (year != null) query['year'] = year;

      final response = await dio.get<Map<String, Object?>>(
        '/api/responder/appointments/statistics',
        queryParameters: query,
      );
      return HospitalStatisticsJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<VerifyQrResult> verifyQrCode({
    required String token,
    int? staffHospitalId,
  }) async {
    try {
      final query = <String, Object?>{};
      if (staffHospitalId != null) query['staffHospitalId'] = staffHospitalId;

      final response = await dio.post<Map<String, Object?>>(
        '/api/responder/appointments/verify-qr',
        queryParameters: query,
        data: {'token': token},
      );
      return AppointmentJson.verifyQrResultFromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<VerifyQrResult> checkInAppointment({
    required int appointmentId,
    int? staffHospitalId,
  }) async {
    try {
      final query = <String, Object?>{};
      if (staffHospitalId != null) query['staffHospitalId'] = staffHospitalId;

      final response = await dio.post<Map<String, Object?>>(
        '/api/responder/appointments/$appointmentId/check-in',
        queryParameters: query,
      );
      return AppointmentJson.verifyQrResultFromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<void> updateHospitalSchedule({
    required int hospitalId,
    required String workingHoursStart,
    required String workingHoursEnd,
    required int slotDurationMinutes,
    required String availableDays,
  }) async {
    try {
      await dio.put<void>(
        '/api/responder/appointments/hospitals/$hospitalId/schedule',
        data: {
          'workingHoursStart': workingHoursStart,
          'workingHoursEnd': workingHoursEnd,
          'slotDurationMinutes': slotDurationMinutes,
          'availableDays': availableDays,
        },
      );
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<void> blockSlot({
    required int hospitalId,
    String? department,
    required DateTime blockedDate,
    String? timeSlot,
    String? reason,
  }) async {
    try {
      await dio.post<void>(
        '/api/responder/appointments/hospitals/blocked-slots',
        data: {
          'hospitalId': hospitalId,
          'department': department,
          'blockedDate': blockedDate.toIso8601String().split('T').first,
          'timeSlot': timeSlot,
          'reason': reason,
        },
      );
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<void> unblockSlot(int id) async {
    try {
      await dio.delete<void>('/api/responder/appointments/hospitals/blocked-slots/$id');
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }
}
