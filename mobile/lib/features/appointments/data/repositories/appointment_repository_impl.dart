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
import '../../domain/repositories/appointment_repository.dart';
import '../datasources/appointment_remote_data_source.dart';

/// Dépôt des rendez-vous : le serveur est la seule source, une panne reste visible à l’écran.
class AppointmentRepositoryImpl implements AppointmentRepository {
  const AppointmentRepositoryImpl(this._remote);

  final AppointmentRemoteDataSource _remote;

  @override
  Future<PageResult<Appointment>> list({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) => _remote.list(filter: filter, page: page, size: size);

  @override
  Future<PageResult<Appointment>> searchHospitalAppointments({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) => _remote.searchHospitalAppointments(filter: filter, page: page, size: size);

  @override
  Future<Appointment> getById(int id) => _remote.getById(id);

  @override
  Future<Appointment> create(AppointmentDraft draft) => _remote.create(draft);

  @override
  Future<Appointment> update(int id, AppointmentDraft draft) => _remote.update(id, draft);

  @override
  Future<Appointment> cancel(int id) => _remote.cancel(id);

  @override
  Future<Appointment> decideAppointment({
    required int appointmentId,
    required AppointmentStatus status,
    String? message,
  }) => _remote.decideAppointment(appointmentId: appointmentId, status: status, message: message);

  @override
  Future<List<Hospital>> getHospitals() => _remote.getHospitals();

  @override
  Future<List<AppointmentTimeSlot>> getAvailableSlots({
    required int hospitalId,
    String? department,
    required DateTime date,
  }) => _remote.getAvailableSlots(hospitalId: hospitalId, department: department, date: date);

  @override
  Future<AppointmentModificationRequest> createModificationRequest({
    required int appointmentId,
    required AppointmentDraft draft,
    String? patientMessage,
  }) => _remote.createModificationRequest(
    appointmentId: appointmentId,
    newDate: draft.appointmentDate,
    newTimeSlot: draft.timeSlot,
    newReason: draft.reason,
    patientMessage: patientMessage,
  );

  @override
  Future<PageResult<AppointmentModificationRequest>> getPatientModifications({
    int page = 0,
    int size = 20,
  }) => _remote.getPatientModifications(page: page, size: size);

  @override
  Future<PageResult<AppointmentModificationRequest>> getHospitalPendingModifications({
    int? hospitalId,
    int page = 0,
    int size = 20,
  }) => _remote.getHospitalPendingModifications(hospitalId: hospitalId, page: page, size: size);

  @override
  Future<AppointmentModificationRequest> reviewModificationRequest({
    required int requestId,
    required bool approved,
    String? hospitalResponse,
  }) => _remote.reviewModificationRequest(requestId: requestId, approved: approved, hospitalResponse: hospitalResponse);

  @override
  Future<HospitalStatistics> getHospitalStatistics({
    int? hospitalId,
    int? year,
  }) => _remote.getHospitalStatistics(hospitalId: hospitalId, year: year);

  @override
  Future<VerifyQrResult> verifyQrCode({
    required String token,
    int? staffHospitalId,
  }) => _remote.verifyQrCode(token: token, staffHospitalId: staffHospitalId);

  @override
  Future<VerifyQrResult> checkInAppointment({
    required int appointmentId,
    int? staffHospitalId,
  }) => _remote.checkInAppointment(appointmentId: appointmentId, staffHospitalId: staffHospitalId);

  @override
  Future<void> updateHospitalSchedule({
    required int hospitalId,
    required String workingHoursStart,
    required String workingHoursEnd,
    required int slotDurationMinutes,
    required String availableDays,
  }) => _remote.updateHospitalSchedule(hospitalId: hospitalId, workingHoursStart: workingHoursStart, workingHoursEnd: workingHoursEnd, slotDurationMinutes: slotDurationMinutes, availableDays: availableDays);

  @override
  Future<void> blockSlot({
    required int hospitalId,
    String? department,
    required DateTime blockedDate,
    String? timeSlot,
    String? reason,
  }) => _remote.blockSlot(hospitalId: hospitalId, department: department, blockedDate: blockedDate, timeSlot: timeSlot, reason: reason);

  @override
  Future<void> unblockSlot(int id) => _remote.unblockSlot(id);
}
