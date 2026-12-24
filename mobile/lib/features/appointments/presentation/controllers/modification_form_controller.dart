import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/appointment_draft.dart';
import '../../domain/entities/appointment_modification_request.dart';
import '../providers/appointment_providers.dart';
import 'appointment_detail_controller.dart';
import 'appointment_list_controller.dart';
import 'hospital_modifications_controller.dart';
import 'patient_modifications_controller.dart';

final modificationFormControllerProvider = NotifierProvider<
    ModificationFormController, AsyncValue<AppointmentModificationRequest?>>(
  ModificationFormController.new,
);

class ModificationFormController
    extends Notifier<AsyncValue<AppointmentModificationRequest?>> {
  @override
  AsyncValue<AppointmentModificationRequest?> build() => const AsyncData(null);

  Future<AppointmentModificationRequest?> createModificationRequest({
    required int appointmentId,
    required AppointmentDraft draft,
    String? patientMessage,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = ref.read(appointmentRepositoryProvider);
      final created = await repo.createModificationRequest(
        appointmentId: appointmentId,
        draft: draft,
        patientMessage: patientMessage,
      );
      state = AsyncData(created);
      ref.read(patientModificationsControllerProvider.notifier).refresh();
      ref.read(appointmentDetailControllerProvider(appointmentId).notifier).refresh();
      return created;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }

  Future<AppointmentModificationRequest?> reviewModificationRequest({
    required int requestId,
    required int appointmentId,
    required bool approved,
    String? hospitalResponse,
  }) async {
    state = const AsyncLoading();
    try {
      final repo = ref.read(appointmentRepositoryProvider);
      final updated = await repo.reviewModificationRequest(
        requestId: requestId,
        approved: approved,
        hospitalResponse: hospitalResponse,
      );
      state = AsyncData(updated);
      ref.read(hospitalModificationsControllerProvider.notifier).refresh();
      ref.read(appointmentListControllerProvider.notifier).refresh();
      ref.read(appointmentDetailControllerProvider(appointmentId).notifier).refresh();
      return updated;
    } catch (e, st) {
      state = AsyncError(e, st);
      rethrow;
    }
  }
}
