import '../../../../core/errors/app_failure.dart';
import '../entities/appointment.dart';
import '../repositories/appointment_repository.dart';

class CancelAppointment {
  const CancelAppointment(this.repository);

  final AppointmentRepository repository;

  Future<Appointment> call(int id) async {
    final current = await repository.getById(id);
    if (!current.isCancellable) {
      throw const ApiFailure(
        status: 409,
        code: 'INVALID_STATUS_TRANSITION',
        message: 'Ce rendez-vous ne peut plus être annulé.',
      );
    }
    return repository.cancel(id);
  }
}
