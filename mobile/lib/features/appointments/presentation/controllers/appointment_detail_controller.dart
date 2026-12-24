import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/appointment.dart';
import '../providers/appointment_providers.dart';
import 'appointment_list_controller.dart';

class AppointmentDetailController extends AsyncNotifier<Appointment> {
  AppointmentDetailController(this.id);

  final int id;

  @override
  Future<Appointment> build() async {
    final getDetails = ref.watch(getAppointmentDetailsUseCaseProvider);
    return getDetails(id);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final getDetails = ref.read(getAppointmentDetailsUseCaseProvider);
      return getDetails(id);
    });
  }

  Future<bool> cancelAppointment() async {
    final previousState = state;
    state = const AsyncLoading();

    try {
      final cancelUseCase = ref.read(cancelAppointmentUseCaseProvider);
      final updated = await cancelUseCase(id);
      state = AsyncData(updated);
      ref.read(appointmentListControllerProvider.notifier).refresh();
      return true;
    } catch (e, st) {
      state = AsyncError(e, st);
      state = previousState;
      rethrow;
    }
  }
}

final appointmentDetailControllerProvider =
    AsyncNotifierProvider.family<AppointmentDetailController, Appointment, int>(
  AppointmentDetailController.new,
);
