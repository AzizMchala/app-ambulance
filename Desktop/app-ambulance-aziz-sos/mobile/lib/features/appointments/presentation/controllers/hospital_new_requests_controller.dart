import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/models/page_result.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_filter_query.dart';
import '../../domain/entities/appointment_status.dart';
import '../providers/appointment_providers.dart';

final hospitalRequestsFilterProvider =
    NotifierProvider<HospitalRequestsFilterNotifier, AppointmentFilterQuery>(
  HospitalRequestsFilterNotifier.new,
);

class HospitalRequestsFilterNotifier extends Notifier<AppointmentFilterQuery> {
  @override
  AppointmentFilterQuery build() => const AppointmentFilterQuery(status: AppointmentStatus.pending);

  void updateStatus(AppointmentStatus? status) {
    state = state.copyWith(status: status, clearStatus: status == null);
  }

  void updateSearch(String? search) {
    state = state.copyWith(search: search, clearSearch: search == null || search.isEmpty);
  }

  void updateDate(DateTime? date) {
    state = state.copyWith(date: date, clearDate: date == null);
  }

  void updateDepartment(String? dept) {
    state = state.copyWith(department: dept, clearDepartment: dept == null || dept.isEmpty);
  }

  void reset() {
    state = const AppointmentFilterQuery(status: AppointmentStatus.pending);
  }
}

class HospitalNewRequestsController extends AsyncNotifier<PageResult<Appointment>> {
  HospitalNewRequestsController(this.hospitalId);

  final int? hospitalId;

  @override
  Future<PageResult<Appointment>> build() async {
    final repo = ref.watch(appointmentRepositoryProvider);
    final filter = ref.watch(hospitalRequestsFilterProvider);
    return repo.searchHospitalAppointments(
      filter: filter.copyWith(hospitalId: hospitalId),
      page: 0,
      size: 20,
    );
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(appointmentRepositoryProvider);
      final filter = ref.read(hospitalRequestsFilterProvider);
      return repo.searchHospitalAppointments(
        filter: filter.copyWith(hospitalId: hospitalId),
        page: 0,
        size: 20,
      );
    });
  }

  Future<void> decideAppointment({
    required int appointmentId,
    required AppointmentStatus status,
    String? message,
  }) async {
    final repo = ref.read(appointmentRepositoryProvider);
    await repo.decideAppointment(
      appointmentId: appointmentId,
      status: status,
      message: message,
    );
    await refresh();
  }
}

final hospitalNewRequestsControllerProvider = AsyncNotifierProvider.family<
    HospitalNewRequestsController, PageResult<Appointment>, int?>(
  (hospitalId) => HospitalNewRequestsController(hospitalId),
);
