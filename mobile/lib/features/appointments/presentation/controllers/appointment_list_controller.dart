import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/page_result.dart';
import '../../domain/entities/appointment.dart';
import '../providers/appointment_filter_provider.dart';
import '../providers/appointment_providers.dart';

final appointmentListControllerProvider =
    AsyncNotifierProvider<AppointmentListController, PageResult<Appointment>>(
  AppointmentListController.new,
);

class AppointmentListController extends AsyncNotifier<PageResult<Appointment>> {
  @override
  Future<PageResult<Appointment>> build() async {
    final filter = ref.watch(appointmentFilterProvider);
    final repo = ref.watch(appointmentRepositoryProvider);
    return repo.list(filter: filter, page: 0, size: 20);
  }

  Future<void> refresh() async {
    final filter = ref.read(appointmentFilterProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(appointmentRepositoryProvider);
      return repo.list(filter: filter, page: 0, size: 20);
    });
  }
}
