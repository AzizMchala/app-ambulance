import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/hospital_statistics.dart';
import '../providers/appointment_providers.dart';

class SelectedYearController extends Notifier<int> {
  @override
  int build() => DateTime.now().year;

  void selectYear(int year) => state = year;
}

final selectedYearProvider = NotifierProvider<SelectedYearController, int>(
  SelectedYearController.new,
);

class HospitalStatisticsController extends AsyncNotifier<HospitalStatistics> {
  HospitalStatisticsController(this.hospitalId, this.year);

  final int? hospitalId;
  final int year;

  @override
  Future<HospitalStatistics> build() async {
    final repo = ref.watch(appointmentRepositoryProvider);
    return repo.getHospitalStatistics(hospitalId: hospitalId, year: year);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(appointmentRepositoryProvider);
      return repo.getHospitalStatistics(hospitalId: hospitalId, year: year);
    });
  }
}

final hospitalStatisticsControllerProvider = AsyncNotifierProvider.family<
    HospitalStatisticsController, HospitalStatistics, ({int? hospitalId, int year})>(
  (arg) => HospitalStatisticsController(arg.hospitalId, arg.year),
);
