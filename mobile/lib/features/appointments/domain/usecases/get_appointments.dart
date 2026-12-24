import '../../../../shared/models/page_result.dart';
import '../entities/appointment.dart';
import '../repositories/appointment_repository.dart';

class GetAppointments {
  const GetAppointments(this.repository);

  final AppointmentRepository repository;

  Future<PageResult<Appointment>> call({int page = 0, int size = 20}) {
    return repository.list(page: page, size: size);
  }
}
