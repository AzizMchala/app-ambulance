import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/appointment_filter_query.dart';
import '../../domain/entities/appointment_status.dart';

final appointmentFilterProvider =
    NotifierProvider<AppointmentFilterController, AppointmentFilterQuery>(
  AppointmentFilterController.new,
);

class AppointmentFilterController extends Notifier<AppointmentFilterQuery> {
  @override
  AppointmentFilterQuery build() => const AppointmentFilterQuery();

  void setSearch(String? search) {
    if (search == state.search) return;
    state = state.copyWith(search: search, clearSearch: search == null || search.isEmpty);
  }

  void setStatus(AppointmentStatus? status) {
    state = state.copyWith(status: status, clearStatus: status == null);
  }

  void setHospital(int? hospitalId) {
    state = state.copyWith(hospitalId: hospitalId, clearHospital: hospitalId == null);
  }

  void setDepartment(String? department) {
    state = state.copyWith(department: department, clearDepartment: department == null || department.isEmpty);
  }

  void setDate(DateTime? date) {
    state = state.copyWith(date: date, clearDate: date == null);
  }

  void setDateRange(DateTime? start, DateTime? end) {
    state = state.copyWith(startDate: start, endDate: end, clearDate: start == null && end == null);
  }

  void setQuickDateFilter(QuickDateFilter filter) {
    state = state.copyWith(quickDateFilter: filter, clearDate: filter == QuickDateFilter.none);
  }

  void setSort(String sortBy, String sortOrder) {
    state = state.copyWith(sortBy: sortBy, sortOrder: sortOrder);
  }

  void updateQuery(AppointmentFilterQuery query) {
    state = query;
  }

  void clearAll() {
    state = const AppointmentFilterQuery();
  }
}
