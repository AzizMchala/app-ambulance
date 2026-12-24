import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/page_result.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_filter_query.dart';
import '../providers/appointment_providers.dart';

final hospitalAppointmentFilterProvider =
    NotifierProvider<HospitalAppointmentFilterController, AppointmentFilterQuery>(
  HospitalAppointmentFilterController.new,
);

class HospitalAppointmentFilterController extends Notifier<AppointmentFilterQuery> {
  @override
  AppointmentFilterQuery build() => const AppointmentFilterQuery();

  void updateQuery(AppointmentFilterQuery query) {
    state = query;
  }

  void clearAll() {
    state = const AppointmentFilterQuery();
  }
}

final hospitalAppointmentSearchControllerProvider = AsyncNotifierProvider<
    HospitalAppointmentSearchController, PageResult<Appointment>>(
  HospitalAppointmentSearchController.new,
);

class HospitalAppointmentSearchController extends AsyncNotifier<PageResult<Appointment>> {
  @override
  Future<PageResult<Appointment>> build() async {
    final filter = ref.watch(hospitalAppointmentFilterProvider);
    final repo = ref.watch(appointmentRepositoryProvider);
    return repo.searchHospitalAppointments(filter: filter, page: 0, size: 20);
  }

  Future<void> refresh() async {
    final filter = ref.read(hospitalAppointmentFilterProvider);
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(appointmentRepositoryProvider);
      return repo.searchHospitalAppointments(filter: filter, page: 0, size: 20);
    });
  }
}
