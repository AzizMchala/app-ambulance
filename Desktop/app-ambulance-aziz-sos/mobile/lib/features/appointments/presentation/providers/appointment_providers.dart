import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_provider.dart';
import '../../data/datasources/appointment_remote_data_source.dart';
import '../../data/repositories/appointment_repository_impl.dart';
import '../../domain/entities/appointment_time_slot.dart';
import '../../domain/entities/hospital.dart';
import '../../domain/repositories/appointment_repository.dart';
import '../../domain/usecases/cancel_appointment.dart';
import '../../domain/usecases/create_appointment.dart';
import '../../domain/usecases/get_appointment_details.dart';
import '../../domain/usecases/get_appointments.dart';
import '../../domain/usecases/get_available_slots.dart';
import '../../domain/usecases/get_hospitals.dart';
import '../../domain/usecases/update_appointment.dart';

final appointmentRemoteDataSourceProvider = Provider<AppointmentRemoteDataSource>((ref) {
  return AppointmentRemoteDataSourceImpl(ref.watch(dioProvider));
});

final appointmentRepositoryProvider = Provider<AppointmentRepository>((ref) {
  return AppointmentRepositoryImpl(ref.watch(appointmentRemoteDataSourceProvider));
});

// Cas d'utilisation
final getAppointmentsUseCaseProvider = Provider<GetAppointments>((ref) {
  return GetAppointments(ref.watch(appointmentRepositoryProvider));
});

final getAppointmentDetailsUseCaseProvider = Provider<GetAppointmentDetails>((ref) {
  return GetAppointmentDetails(ref.watch(appointmentRepositoryProvider));
});

final createAppointmentUseCaseProvider = Provider<CreateAppointment>((ref) {
  return CreateAppointment(ref.watch(appointmentRepositoryProvider));
});

final updateAppointmentUseCaseProvider = Provider<UpdateAppointment>((ref) {
  return UpdateAppointment(ref.watch(appointmentRepositoryProvider));
});

final cancelAppointmentUseCaseProvider = Provider<CancelAppointment>((ref) {
  return CancelAppointment(ref.watch(appointmentRepositoryProvider));
});

final getHospitalsUseCaseProvider = Provider<GetHospitals>((ref) {
  return GetHospitals(ref.watch(appointmentRepositoryProvider));
});

final getAvailableSlotsUseCaseProvider = Provider<GetAvailableSlots>((ref) {
  return GetAvailableSlots(ref.watch(appointmentRepositoryProvider));
});

// Providers de données simples
final hospitalsListProvider = FutureProvider<List<Hospital>>((ref) {
  return ref.watch(getHospitalsUseCaseProvider)();
});

final timeSlotsFamilyProvider = FutureProvider.family<List<AppointmentTimeSlot>, ({int hospitalId, String? department, DateTime date})>(
  (ref, arg) {
    return ref.watch(getAvailableSlotsUseCaseProvider)(
      hospitalId: arg.hospitalId,
      department: arg.department,
      date: arg.date,
    );
  },
);
