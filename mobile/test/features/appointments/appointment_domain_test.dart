import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/features/appointments/data/datasources/appointment_remote_data_source.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_draft.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_filter_query.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_modification_request.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_status.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_time_slot.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/hospital.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/hospital_statistics.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/verify_qr_result.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';
import 'package:urgences_medicales/features/appointments/domain/usecases/cancel_appointment.dart';
import 'package:urgences_medicales/features/appointments/domain/usecases/create_appointment.dart';
import 'package:urgences_medicales/features/appointments/domain/usecases/get_appointment_details.dart';
import 'package:urgences_medicales/features/appointments/domain/usecases/get_appointments.dart';
import 'package:urgences_medicales/features/appointments/domain/usecases/get_available_slots.dart';
import 'package:urgences_medicales/features/appointments/domain/usecases/get_hospitals.dart';
import 'package:urgences_medicales/features/appointments/domain/usecases/update_appointment.dart';
import 'package:urgences_medicales/shared/models/page_result.dart';

class FakeAppointmentRemoteDataSource implements AppointmentRemoteDataSource {
  @override
  Future<PageResult<Appointment>> list({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) async => throw const NotFoundFailure();

  @override
  Future<PageResult<Appointment>> searchHospitalAppointments({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) async => throw const NotFoundFailure();

  @override
  Future<Appointment> getById(int id) async => throw const NotFoundFailure();

  @override
  Future<Appointment> create(AppointmentDraft draft) async => throw const NotFoundFailure();

  @override
  Future<Appointment> update(int id, AppointmentDraft draft) async => throw const NotFoundFailure();

  @override
  Future<Appointment> cancel(int id) async => throw const NotFoundFailure();

  @override
  Future<Appointment> decideAppointment({
    required int appointmentId,
    required AppointmentStatus status,
    String? message,
  }) async => throw const NotFoundFailure();

  @override
  Future<List<Hospital>> getHospitals() async => throw const NotFoundFailure();

  @override
  Future<List<AppointmentTimeSlot>> getAvailableSlots({
    required int hospitalId,
    String? department,
    required DateTime date,
  }) async => throw const NotFoundFailure();

  @override
  Future<void> updateHospitalSchedule({
    required int hospitalId,
    required String workingHoursStart,
    required String workingHoursEnd,
    required int slotDurationMinutes,
    required String availableDays,
  }) async {}

  @override
  Future<void> blockSlot({
    required int hospitalId,
    String? department,
    required DateTime blockedDate,
    String? timeSlot,
    String? reason,
  }) async {}

  @override
  Future<void> unblockSlot(int id) async {}

  @override
  Future<VerifyQrResult> verifyQrCode({
    required String token,
    int? staffHospitalId,
  }) async => throw const NotFoundFailure();

  @override
  Future<VerifyQrResult> checkInAppointment({
    required int appointmentId,
    int? staffHospitalId,
  }) async => throw const NotFoundFailure();

  @override
  Future<AppointmentModificationRequest> createModificationRequest({
    required int appointmentId,
    required DateTime newDate,
    required String newTimeSlot,
    required String newReason,
    String? patientMessage,
  }) async => throw const NotFoundFailure();

  @override
  Future<PageResult<AppointmentModificationRequest>> getPatientModifications({
    int page = 0,
    int size = 20,
  }) async => throw const NotFoundFailure();

  @override
  Future<PageResult<AppointmentModificationRequest>> getHospitalPendingModifications({
    int? hospitalId,
    int page = 0,
    int size = 20,
  }) async => throw const NotFoundFailure();

  @override
  Future<AppointmentModificationRequest> reviewModificationRequest({
    required int requestId,
    required bool approved,
    String? hospitalResponse,
  }) async => throw const NotFoundFailure();

  @override
  Future<HospitalStatistics> getHospitalStatistics({
    int? hospitalId,
    int? year,
  }) async => throw const NotFoundFailure();
}

void main() {
  late AppointmentRepository repo;

  setUp(() {
    repo = AppointmentRepositoryImpl(FakeAppointmentRemoteDataSource(), useMockFallback: true);
  });

  group('GetAppointments & GetHospitals', () {
    test('récupère la liste initiale des hôpitaux et rendez-vous', () async {
      final getHospitals = GetHospitals(repo);
      final getAppointments = GetAppointments(repo);

      final hospitals = await getHospitals();
      expect(hospitals.length, greaterThanOrEqualTo(3));
      expect(hospitals.first.name, contains('Habib Bourguiba'));

      final list = await getAppointments();
      expect(list.items.length, greaterThanOrEqualTo(2));
    });

    test('récupère les créneaux disponibles', () async {
      final getSlots = GetAvailableSlots(repo);
      final slots = await getSlots(
        hospitalId: 1,
        date: DateTime.now().add(const Duration(days: 2)),
      );

      expect(slots, isNotEmpty);
      expect(slots.any((s) => s.slot == '09:00 - 09:30'), isTrue);
    });
  });

  group('CreateAppointment Validation & Execution', () {
    test('rejette un motif vide ou trop court', () async {
      final create = CreateAppointment(repo);
      final draftShort = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: DateTime.now().add(const Duration(days: 1)),
        timeSlot: '10:00 - 10:30',
        reason: 'Mal',
      );

      expect(() => create(draftShort), throwsA(isA<ValidationFailure>()));
    });

    test('crée un rendez-vous valide', () async {
      final create = CreateAppointment(repo);
      final validDraft = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: DateTime.now().add(const Duration(days: 3)),
        timeSlot: '14:00 - 14:30',
        reason: 'Consultation spécifique de contrôle',
      );

      final created = await create(validDraft);
      expect(created.id, greaterThan(0));
      expect(created.status, AppointmentStatus.pending);
      expect(created.reason, 'Consultation spécifique de contrôle');
    });

    test('bloque la création en cas de créneau déjà pris', () async {
      final create = CreateAppointment(repo);
      final futureDate = DateTime.now().add(const Duration(days: 4));

      final draft = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: futureDate,
        timeSlot: '11:00 - 11:30',
        reason: 'Consultation initiale',
      );

      await create(draft);

      // Deuxième tentative avec le même créneau et la même date
      expect(() => create(draft), throwsA(isA<ApiFailure>()));
    });
  });

  group('Update & Cancel Appointment', () {
    test('annule un rendez-vous en attente ou confirmé', () async {
      final cancel = CancelAppointment(repo);
      final getDetails = GetAppointmentDetails(repo);

      final initial = await getDetails(102);
      expect(initial.status, AppointmentStatus.pending);

      final cancelled = await cancel(102);
      expect(cancelled.status, AppointmentStatus.cancelled);
    });

    test('met à jour un rendez-vous modifiable', () async {
      final update = UpdateAppointment(repo);

      final draft = AppointmentDraft(
        hospitalId: 2,
        hospitalName: 'Hôpital Charles Nicolle',
        department: 'Médecine Générale',
        appointmentDate: DateTime.now().add(const Duration(days: 6)),
        timeSlot: '14:00 - 14:30',
        reason: 'Nouveau motif de consultation mis à jour',
      );

      final updated = await update(102, draft);
      expect(updated.reason, 'Nouveau motif de consultation mis à jour');
      expect(updated.timeSlot, '14:00 - 14:30');
    });
  });
}
