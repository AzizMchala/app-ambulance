import '../entities/hospital.dart';
import '../repositories/appointment_repository.dart';

class GetHospitals {
  const GetHospitals(this.repository);

  final AppointmentRepository repository;

  Future<List<Hospital>> call() {
    return repository.getHospitals();
  }
}
