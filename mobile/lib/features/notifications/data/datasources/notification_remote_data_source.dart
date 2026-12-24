import 'package:dio/dio.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../shared/models/page_result.dart';
import '../../domain/entities/app_notification.dart';
import '../models/notification_json.dart';

abstract class NotificationRemoteDataSource {
  Future<PageResult<AppNotification>> list({int page = 0, int size = 20});
  Future<int> unreadCount();
  Future<AppNotification> markAsRead(int notificationId);
  Future<void> markAllAsRead();
}

class NotificationRemoteDataSourceImpl implements NotificationRemoteDataSource {
  NotificationRemoteDataSourceImpl(this.dio);

  final Dio dio;

  @override
  Future<PageResult<AppNotification>> list({int page = 0, int size = 20}) async {
    try {
      final response = await dio.get<Map<String, Object?>>(
        '/api/notifications',
        queryParameters: {'page': page, 'size': size},
      );
      final data = response.data!;
      return PageResult.fromJson(data, NotificationJson.fromJson);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<int> unreadCount() async {
    try {
      final response = await dio.get<Map<String, Object?>>('/api/notifications/unread-count');
      final data = response.data!;
      return (data['unreadCount']! as num).toInt();
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<AppNotification> markAsRead(int notificationId) async {
    try {
      final response = await dio.post<Map<String, Object?>>('/api/notifications/$notificationId/read');
      return NotificationJson.fromJson(response.data!);
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }

  @override
  Future<void> markAllAsRead() async {
    try {
      await dio.post<void>('/api/notifications/read-all');
    } on DioException catch (e) {
      throw failureFromDio(e);
    }
  }
}
