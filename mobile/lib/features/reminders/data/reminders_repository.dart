import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_guard.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/medication_reminder.dart';

/// Accès aux routes `/api/reminders`.
class RemindersRepository {
  const RemindersRepository(this._dio);

  static const _path = '/api/reminders';

  final Dio _dio;

  Future<List<MedicationReminder>> list() => guardApi(() async {
    final r = await _dio.get<Object?>(_path);
    return (r.data! as List).map(_parse).toList();
  });

  Future<MedicationReminder> create(MedicationReminderInput input) => guardApi(() async {
    final r = await _dio.post<Object?>(_path, data: input.toJson());
    return _parse(r.data);
  });

  Future<MedicationReminder> update(String id, MedicationReminderInput input) => guardApi(() async {
    final r = await _dio.put<Object?>('$_path/$id', data: input.toJson());
    return _parse(r.data);
  });

  Future<void> delete(String id) => guardApi(() async {
    await _dio.delete<void>('$_path/$id');
  });

  Future<MedicationReminder> confirmIntake(String id) => guardApi(() async {
    final r = await _dio.post<Object?>('$_path/$id/confirm-intake');
    return _parse(r.data);
  });

  Future<MedicationReminder> snooze(String id) => guardApi(() async {
    final r = await _dio.post<Object?>('$_path/$id/snooze');
    return _parse(r.data);
  });

  static MedicationReminder _parse(Object? data) =>
      MedicationReminder.fromJson((data! as Map).cast<String, Object?>());
}

final remindersRepositoryProvider = Provider<RemindersRepository>(
  (ref) => RemindersRepository(ref.watch(dioProvider)),
);
