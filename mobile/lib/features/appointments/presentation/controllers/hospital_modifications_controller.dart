import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/page_result.dart';
import '../../domain/entities/appointment_modification_request.dart';
import '../providers/appointment_providers.dart';

final hospitalModificationsControllerProvider = AsyncNotifierProvider<
    HospitalModificationsController, PageResult<AppointmentModificationRequest>>(
  HospitalModificationsController.new,
);

class HospitalModificationsController
    extends AsyncNotifier<PageResult<AppointmentModificationRequest>> {
  @override
  Future<PageResult<AppointmentModificationRequest>> build() async {
    final repo = ref.watch(appointmentRepositoryProvider);
    return repo.getHospitalPendingModifications(page: 0, size: 20);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(appointmentRepositoryProvider);
      return repo.getHospitalPendingModifications(page: 0, size: 20);
    });
  }
}
