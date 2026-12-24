import '../entities/appointment.dart';
import '../repositories/appointment_repository.dart';

class GetAppointmentDetails {
  const GetAppointmentDetails(this.repository);

  final AppointmentRepository repository;

  Future<Appointment> call(int id) {
    return repository.getById(id);
  }
}
