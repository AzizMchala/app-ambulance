import '../../domain/entities/hospital_statistics.dart';

abstract class HospitalStatisticsJson {
  static HospitalStatistics fromJson(Map<String, Object?> json) {
    final breakdownList = (json['monthlyBreakdown'] as List? ?? const [])
        .map((item) {
          final map = item as Map<String, Object?>;
          return MonthlyAppointmentCount(
            month: (map['month']! as num).toInt(),
            count: (map['count']! as num).toInt(),
          );
        })
        .toList();

    return HospitalStatistics(
      totalAppointments: (json['totalAppointments']! as num).toInt(),
      confirmedAppointments: (json['confirmedAppointments']! as num).toInt(),
      pendingAppointments: (json['pendingAppointments']! as num).toInt(),
      cancelledAppointments: (json['cancelledAppointments']! as num).toInt(),
      rejectedAppointments: json['rejectedAppointments'] != null
          ? (json['rejectedAppointments']! as num).toInt()
          : 0,
      completedAppointments: json['completedAppointments'] != null
          ? (json['completedAppointments']! as num).toInt()
          : 0,
      selectedYear: (json['selectedYear']! as num).toInt(),
      peakMonth: (json['peakMonth']! as num).toInt(),
      monthlyAverage: (json['monthlyAverage']! as num).toDouble(),
      monthlyBreakdown: breakdownList,
    );
  }
}
