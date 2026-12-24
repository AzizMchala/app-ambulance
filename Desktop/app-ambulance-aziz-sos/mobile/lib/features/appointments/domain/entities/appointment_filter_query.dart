import 'package:flutter/foundation.dart';

import 'appointment_status.dart';

enum QuickDateFilter {
  none,
  today,
  tomorrow,
  thisWeek,
  thisMonth;

  String get label => switch (this) {
        QuickDateFilter.none => 'Toutes les dates',
        QuickDateFilter.today => 'Aujourd\'hui',
        QuickDateFilter.tomorrow => 'Demain',
        QuickDateFilter.thisWeek => 'Cette semaine',
        QuickDateFilter.thisMonth => 'Ce mois',
      };
}

@immutable
class AppointmentFilterQuery {
  const AppointmentFilterQuery({
    this.search,
    this.hospitalId,
    this.department,
    this.status,
    this.date,
    this.startDate,
    this.endDate,
    this.quickDateFilter = QuickDateFilter.none,
    this.sortBy = 'createdAt',
    this.sortOrder = 'DESC',
    this.timeSlot,
  });

  final String? search;
  final int? hospitalId;
  final String? department;
  final AppointmentStatus? status;
  final DateTime? date;
  final DateTime? startDate;
  final DateTime? endDate;
  final QuickDateFilter quickDateFilter;
  final String sortBy;
  final String sortOrder;
  final String? timeSlot;

  bool get isEmpty =>
      (search == null || search!.trim().isEmpty) &&
      hospitalId == null &&
      (department == null || department!.trim().isEmpty) &&
      status == null &&
      date == null &&
      startDate == null &&
      endDate == null &&
      quickDateFilter == QuickDateFilter.none &&
      (timeSlot == null || timeSlot!.trim().isEmpty) &&
      sortBy == 'createdAt' &&
      sortOrder == 'DESC';

  int get activeFilterCount {
    var count = 0;
    if (search != null && search!.trim().isNotEmpty) count++;
    if (hospitalId != null) count++;
    if (department != null && department!.trim().isNotEmpty) count++;
    if (status != null) count++;
    if (date != null || startDate != null || endDate != null || quickDateFilter != QuickDateFilter.none) count++;
    if (timeSlot != null && timeSlot!.trim().isNotEmpty) count++;
    if (sortBy != 'createdAt' || sortOrder != 'DESC') count++;
    return count;
  }

  AppointmentFilterQuery copyWith({
    String? search,
    int? hospitalId,
    String? department,
    AppointmentStatus? status,
    DateTime? date,
    DateTime? startDate,
    DateTime? endDate,
    QuickDateFilter? quickDateFilter,
    String? sortBy,
    String? sortOrder,
    String? timeSlot,
    bool clearSearch = false,
    bool clearHospital = false,
    bool clearDepartment = false,
    bool clearStatus = false,
    bool clearDate = false,
    bool clearTimeSlot = false,
  }) {
    return AppointmentFilterQuery(
      search: clearSearch ? null : (search ?? this.search),
      hospitalId: clearHospital ? null : (hospitalId ?? this.hospitalId),
      department: clearDepartment ? null : (department ?? this.department),
      status: clearStatus ? null : (status ?? this.status),
      date: clearDate ? null : (date ?? this.date),
      startDate: clearDate ? null : (startDate ?? this.startDate),
      endDate: clearDate ? null : (endDate ?? this.endDate),
      quickDateFilter: clearDate ? QuickDateFilter.none : (quickDateFilter ?? this.quickDateFilter),
      sortBy: sortBy ?? this.sortBy,
      sortOrder: sortOrder ?? this.sortOrder,
      timeSlot: clearTimeSlot ? null : (timeSlot ?? this.timeSlot),
    );
  }

  Map<String, Object?> toQueryParams({int page = 0, int size = 20}) {
    final map = <String, Object?>{
      'page': page,
      'size': size,
      'sortBy': sortBy,
      'sortOrder': sortOrder,
    };

    if (search != null && search!.trim().isNotEmpty) map['search'] = search!.trim();
    if (hospitalId != null) map['hospitalId'] = hospitalId;
    if (department != null && department!.trim().isNotEmpty) map['department'] = department!.trim();
    if (status != null) map['status'] = status!.jsonValue;
    if (timeSlot != null && timeSlot!.trim().isNotEmpty) map['timeSlot'] = timeSlot!.trim();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (date != null) {
      map['date'] = date!.toIso8601String().split('T').first;
    } else if (startDate != null || endDate != null) {
      if (startDate != null) map['startDate'] = startDate!.toIso8601String().split('T').first;
      if (endDate != null) map['endDate'] = endDate!.toIso8601String().split('T').first;
    } else {
      switch (quickDateFilter) {
        case QuickDateFilter.today:
          map['date'] = today.toIso8601String().split('T').first;
          break;
        case QuickDateFilter.tomorrow:
          map['date'] = today.add(const Duration(days: 1)).toIso8601String().split('T').first;
          break;
        case QuickDateFilter.thisWeek:
          map['startDate'] = today.subtract(Duration(days: today.weekday - 1)).toIso8601String().split('T').first;
          map['endDate'] = today.add(Duration(days: 7 - today.weekday)).toIso8601String().split('T').first;
          break;
        case QuickDateFilter.thisMonth:
          map['startDate'] = DateTime(today.year, today.month, 1).toIso8601String().split('T').first;
          map['endDate'] = DateTime(today.year, today.month + 1, 0).toIso8601String().split('T').first;
          break;
        case QuickDateFilter.none:
          break;
      }
    }

    return map;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AppointmentFilterQuery &&
          runtimeType == other.runtimeType &&
          search == other.search &&
          hospitalId == other.hospitalId &&
          department == other.department &&
          status == other.status &&
          date == other.date &&
          startDate == other.startDate &&
          endDate == other.endDate &&
          quickDateFilter == other.quickDateFilter &&
          sortBy == other.sortBy &&
          sortOrder == other.sortOrder &&
          timeSlot == other.timeSlot;

  @override
  int get hashCode => Object.hash(
        search,
        hospitalId,
        department,
        status,
        date,
        startDate,
        endDate,
        quickDateFilter,
        sortBy,
        sortOrder,
        timeSlot,
      );
}
