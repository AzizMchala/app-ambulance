import '../../../../core/errors/app_failure.dart';
import '../entities/appointment.dart';
import '../entities/appointment_draft.dart';
import '../repositories/appointment_repository.dart';

class CreateAppointment {
  const CreateAppointment(this.repository);

  final AppointmentRepository repository;

  Future<Appointment> call(AppointmentDraft draft) async {
    final fields = <String, String>{};

    if (draft.hospitalId <= 0) {
      fields['hospitalId'] = 'Veuillez sélectionner un hôpital.';
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final apptDate = DateTime(draft.appointmentDate.year, draft.appointmentDate.month, draft.appointmentDate.day);
    if (apptDate.isBefore(today)) {
      fields['appointmentDate'] = 'Impossible de réserver une date passée.';
    }

    if (draft.timeSlot.trim().isEmpty) {
      fields['timeSlot'] = 'Veuillez sélectionner un créneau horaire.';
    }

    final reason = draft.reason.trim();
    if (reason.isEmpty) {
      fields['reason'] = 'Veuillez préciser le motif de consultation.';
    } else if (reason.length < 5) {
      fields['reason'] = 'Le motif doit contenir au moins 5 caractères.';
    }

    if (fields.isNotEmpty) {
      throw ValidationFailure(fields);
    }

    return repository.create(draft);
  }
}
