import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/page_result.dart';
import '../../domain/entities/appointment_modification_request.dart';
import '../providers/appointment_providers.dart';

final patientModificationsControllerProvider = AsyncNotifierProvider<
    PatientModificationsController, PageResult<AppointmentModificationRequest>>(
  PatientModificationsController.new,
);

class PatientModificationsController
    extends AsyncNotifier<PageResult<AppointmentModificationRequest>> {
  @override
  Future<PageResult<AppointmentModificationRequest>> build() async {
    final repo = ref.watch(appointmentRepositoryProvider);
    return repo.getPatientModifications(page: 0, size: 20);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(appointmentRepositoryProvider);
      return repo.getPatientModifications(page: 0, size: 20);
    });
  }
}
