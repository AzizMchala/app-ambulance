import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/appointments/data/models/appointment_json.dart';
import 'package:urgences_medicales/features/appointments/data/models/hospital_json.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_draft.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_status.dart';

void main() {
  group('AppointmentStatus', () {
    test('propriétés visuelles et règles métier', () {
      expect(AppointmentStatus.pending.isEditable, true);
      expect(AppointmentStatus.confirmed.isEditable, false);
      expect(AppointmentStatus.rejected.isEditable, false);

      expect(AppointmentStatus.pending.isCancellable, true);
      expect(AppointmentStatus.confirmed.isCancellable, true);
      expect(AppointmentStatus.completed.isCancellable, false);
      expect(AppointmentStatus.cancelled.isCancellable, false);

      expect(AppointmentStatus.pending.isTerminal, false);
      expect(AppointmentStatus.completed.isTerminal, true);
      expect(AppointmentStatus.cancelled.isTerminal, true);
      expect(AppointmentStatus.rejected.isTerminal, true);
    });

    test('conversion depuis JSON', () {
      expect(AppointmentStatus.fromJson('PENDING'), AppointmentStatus.pending);
      expect(AppointmentStatus.fromJson('confirmed'), AppointmentStatus.confirmed);
      expect(AppointmentStatus.fromJson('UNKNOWN'), AppointmentStatus.pending);
    });
  });

  group('AppointmentJson & HospitalJson', () {
    test('Hospital JSON conversion', () {
      final json = {
        'id': 1,
        'name': 'Hôpital Habib Bourguiba',
        'address': 'Av. Bourguiba',
        'city': 'Tunis',
        'phone': '+216 71 000 000',
        'department': 'Cardiologie',
        'availableDays': [1, 2, 3, 4, 5],
      };

      final hospital = HospitalJson.fromJson(json);
      expect(hospital.id, 1);
      expect(hospital.name, 'Hôpital Habib Bourguiba');
      expect(hospital.fullAddress, 'Av. Bourguiba, Tunis');

      final serialized = HospitalJson.toJson(hospital);
      expect(serialized['id'], 1);
      expect(serialized['name'], 'Hôpital Habib Bourguiba');
    });

    test('Appointment JSON conversion', () {
      final json = {
        'id': 10,
        'hospitalId': 1,
        'hospitalName': 'Hôpital Charles Nicolle',
        'department': 'Pédiatrie',
        'appointmentDate': '2026-12-01T00:00:00.000Z',
        'timeSlot': '09:00 - 09:30',
        'reason': 'Consultation générale',
        'additionalInfo': 'Première visite',
        'status': 'PENDING',
        'decisionMessage': null,
        'createdAt': '2026-11-25T10:00:00.000Z',
        'updatedAt': '2026-11-25T10:00:00.000Z',
      };

      final appt = AppointmentJson.fromJson(json);
      expect(appt.id, 10);
      expect(appt.hospitalName, 'Hôpital Charles Nicolle');
      expect(appt.status, AppointmentStatus.pending);
      expect(appt.additionalInfo, 'Première visite');
    });

    test('Draft conversion to JSON', () {
      final draft = AppointmentDraft(
        hospitalId: 2,
        hospitalName: 'Hôpital Mami',
        department: 'Pneumologie',
        appointmentDate: DateTime(2026, 12, 5),
        timeSlot: '10:00 - 10:30',
        reason: 'Contrôle respiratoire',
        additionalInfo: 'Pas d\'antécédent',
      );

      final json = AppointmentJson.draftToJson(draft);
      expect(json['hospitalId'], 2);
      expect(json['appointmentDate'], '2026-12-05');
      expect(json['timeSlot'], '10:00 - 10:30');
      expect(json['reason'], 'Contrôle respiratoire');
    });
  });
}
