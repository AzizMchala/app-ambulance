import '../entities/appointment_time_slot.dart';
import '../repositories/appointment_repository.dart';

class GetAvailableSlots {
  const GetAvailableSlots(this.repository);

  final AppointmentRepository repository;

  Future<List<AppointmentTimeSlot>> call({
    required int hospitalId,
    String? department,
    required DateTime date,
  }) {
    return repository.getAvailableSlots(hospitalId: hospitalId, department: department, date: date);
  }
}
