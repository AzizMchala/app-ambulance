import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_draft.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_modification_request.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_status.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';

import 'appointment_domain_test.dart';

void main() {
  late AppointmentRepository repo;

  setUp(() {
    repo = AppointmentRepositoryImpl(FakeAppointmentRemoteDataSource(), useMockFallback: true);
  });

  group('Appointment Modification Workflow', () {
    test('création réussie d\'une demande de modification par le patient', () async {
      final now = DateTime.now();
      final draft = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: now.add(const Duration(days: 4)),
        timeSlot: '14:00 - 14:30',
        reason: 'Nouvelle raison de consultation décalée',
      );

      final mod = await repo.createModificationRequest(
        appointmentId: 101,
        draft: draft,
        patientMessage: 'Changement d\'emploi du temps',
      );

      expect(mod.id, greaterThan(0));
      expect(mod.appointmentId, 101);
      expect(mod.status, ModificationStatus.pending);
      expect(mod.newTimeSlot, '14:00 - 14:30');
      expect(mod.patientMessage, 'Changement d\'emploi du temps');

      // Le rendez-vous d'origine reste inchangé tant que la demande est en attente
      final original = await repo.getById(101);
      expect(original.timeSlot, '09:00 - 09:30');
      expect(original.appointmentDate.day, isNot(now.add(const Duration(days: 4)).day));
    });

    test('rejet des demandes de modification en doublon', () async {
      final now = DateTime.now();
      final draft = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: now.add(const Duration(days: 4)),
        timeSlot: '14:00 - 14:30',
        reason: 'Première modification',
      );

      await repo.createModificationRequest(
        appointmentId: 101,
        draft: draft,
      );

      // Seconde demande de modification sur le même rendez-vous alors que la première est PENDING
      expect(
        () => repo.createModificationRequest(
          appointmentId: 101,
          draft: draft,
        ),
        throwsA(isA<ApiFailure>()),
      );
    });

    test('l\'hôpital approuve la demande : le rendez-vous d\'origine est mis à jour atomiquement', () async {
      final now = DateTime.now();
      final targetDate = DateTime(now.year, now.month, now.day).add(const Duration(days: 4));
      final draft = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: targetDate,
        timeSlot: '15:00 - 15:30',
        reason: 'Consultation décalée approuvée',
      );

      final mod = await repo.createModificationRequest(
        appointmentId: 101,
        draft: draft,
      );

      final reviewed = await repo.reviewModificationRequest(
        requestId: mod.id,
        approved: true,
        hospitalResponse: 'Modification acceptée par le secrétariat',
      );

      expect(reviewed.status, ModificationStatus.approved);
      expect(reviewed.hospitalResponse, 'Modification acceptée par le secrétariat');

      // Le rendez-vous d'origine a été mis à jour après approbation
      final updatedAppt = await repo.getById(101);
      expect(updatedAppt.timeSlot, '15:00 - 15:30');
      expect(updatedAppt.reason, 'Consultation décalée approuvée');
    });

    test('l\'hôpital me refuse la demande : le rendez-vous d\'origine reste strictement inchangé', () async {
      final now = DateTime.now();
      final original = await repo.getById(102);

      final draft = AppointmentDraft(
        hospitalId: 2,
        hospitalName: 'Hôpital Charles Nicolle',
        department: 'Médecine Générale',
        appointmentDate: now.add(const Duration(days: 6)),
        timeSlot: '10:00 - 10:30',
        reason: 'Demande refusée',
      );

      final mod = await repo.createModificationRequest(
        appointmentId: 102,
        draft: draft,
      );

      final reviewed = await repo.reviewModificationRequest(
        requestId: mod.id,
        approved: false,
        hospitalResponse: 'Créneau indisponible dans le service',
      );

      expect(reviewed.status, ModificationStatus.rejected);
      expect(reviewed.hospitalResponse, 'Créneau indisponible dans le service');

      // Le rendez-vous d'origine est intact
      final apptAfterRejection = await repo.getById(102);
      expect(apptAfterRejection.timeSlot, original.timeSlot);
      expect(apptAfterRejection.appointmentDate, original.appointmentDate);
      expect(apptAfterRejection.status, AppointmentStatus.pending);
    });
  });
}
