import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_guard.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/intervention_report.dart';

abstract interface class ReportRepository {
  Future<List<InterventionReport>> list();
  Future<List<ReportableMission>> pendingMissions();
  Future<InterventionReport> get(String id);

  /// Crée le rapport si [id] est `null`. Le serveur verrouille un rapport soumis.
  Future<InterventionReport> save(String? id, Map<String, Object?> data, {required bool submit});
  Future<void> deleteDraft(String id);
}

class HttpReportRepository implements ReportRepository {
  const HttpReportRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<InterventionReport>> list() => guardApi(() async {
    final r = await _dio.get<List<Object?>>('/api/reports');
    return [for (final item in r.data!) InterventionReport(item! as Map<String, Object?>)];
  });

  @override
  Future<List<ReportableMission>> pendingMissions() => guardApi(() async {
    final r = await _dio.get<List<Object?>>('/api/reports/pending-missions');
    return [for (final item in r.data!) ReportableMission.fromJson(item! as Map<String, Object?>)];
  });

  @override
  Future<InterventionReport> get(String id) =>
      guardApi(() async => InterventionReport((await _dio.get<Map<String, Object?>>('/api/reports/$id')).data!));

  @override
  Future<InterventionReport> save(String? id, Map<String, Object?> data, {required bool submit}) => guardApi(() async {
    final body = {...data, 'status': submit ? 'SUBMITTED' : 'DRAFT'};
    final r = id == null
        ? await _dio.post<Map<String, Object?>>('/api/reports', data: body)
        : await _dio.put<Map<String, Object?>>('/api/reports/$id', data: body);
    return InterventionReport(r.data!);
  });

  @override
  Future<void> deleteDraft(String id) => guardApi(() => _dio.delete<void>('/api/reports/$id'));
}

final reportRepositoryProvider = Provider<ReportRepository>((ref) => HttpReportRepository(ref.watch(dioProvider)));

final reportListProvider = FutureProvider.autoDispose((ref) => ref.watch(reportRepositoryProvider).list());
final pendingMissionsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(reportRepositoryProvider).pendingMissions(),
);
final reportProvider = FutureProvider.autoDispose.family<InterventionReport, String>(
  (ref, id) => ref.watch(reportRepositoryProvider).get(id),
);
