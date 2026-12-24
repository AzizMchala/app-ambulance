import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_draft.dart';
import '../providers/appointment_providers.dart';
import 'appointment_detail_controller.dart';
import 'appointment_list_controller.dart';

class AppointmentFormController extends Notifier<AsyncValue<Appointment?>> {
  @override
  AsyncValue<Appointment?> build() => const AsyncData(null);

  Future<Appointment?> createAppointment(AppointmentDraft draft) async {
    state = const AsyncLoading();
    try {
      final createUseCase = ref.read(createAppointmentUseCaseProvider);
      final appointment = await createUseCase(draft);
      state = AsyncData(appointment);
      ref.read(appointmentListControllerProvider.notifier).refresh();
      return appointment;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  Future<Appointment?> updateAppointment(int id, AppointmentDraft draft) async {
    state = const AsyncLoading();
    try {
      final updateUseCase = ref.read(updateAppointmentUseCaseProvider);
      final appointment = await updateUseCase(id, draft);
      state = AsyncData(appointment);
      ref.read(appointmentListControllerProvider.notifier).refresh();
      ref.read(appointmentDetailControllerProvider(id).notifier).refresh();
      return appointment;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  void reset() {
    state = const AsyncData(null);
  }
}

final appointmentFormControllerProvider =
    NotifierProvider<AppointmentFormController, AsyncValue<Appointment?>>(
  AppointmentFormController.new,
);
