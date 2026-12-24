import 'package:flutter/foundation.dart';

@immutable
class MonthlyAppointmentCount {
  const MonthlyAppointmentCount({
    required this.month,
    required this.count,
  });

  final int month; // 1 to 12
  final int count;

  static const _monthNames = [
    'Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin',
    'Juil', 'Août', 'Sept', 'Oct', 'Nov', 'Déc'
  ];

  static const _fullMonthNames = [
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
    'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre'
  ];

  String get monthShortName => (month >= 1 && month <= 12) ? _monthNames[month - 1] : '$month';
  String get monthFullName => (month >= 1 && month <= 12) ? _fullMonthNames[month - 1] : '$month';
}

@immutable
class HospitalStatistics {
  const HospitalStatistics({
    required this.totalAppointments,
    required this.confirmedAppointments,
    required this.pendingAppointments,
    required this.cancelledAppointments,
    required this.rejectedAppointments,
    required this.completedAppointments,
    required this.selectedYear,
    required this.peakMonth,
    required this.monthlyAverage,
    required this.monthlyBreakdown,
  });

  final int totalAppointments;
  final int confirmedAppointments;
  final int pendingAppointments;
  final int cancelledAppointments;
  final int rejectedAppointments;
  final int completedAppointments;
  final int selectedYear;
  final int peakMonth;
  final double monthlyAverage;
  final List<MonthlyAppointmentCount> monthlyBreakdown;

  String get peakMonthName => (peakMonth >= 1 && peakMonth <= 12)
      ? MonthlyAppointmentCount._fullMonthNames[peakMonth - 1]
      : '$peakMonth';

  double get confirmedPercentage =>
      totalAppointments > 0 ? (confirmedAppointments / totalAppointments) * 100 : 0.0;

  double get pendingPercentage =>
      totalAppointments > 0 ? (pendingAppointments / totalAppointments) * 100 : 0.0;

  double get cancelledPercentage =>
      totalAppointments > 0 ? (cancelledAppointments / totalAppointments) * 100 : 0.0;
}
