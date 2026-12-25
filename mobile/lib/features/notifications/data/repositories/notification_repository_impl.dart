import '../../../../shared/models/page_result.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_data_source.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  const NotificationRepositoryImpl(this._remote);

  final NotificationRemoteDataSource _remote;

  @override
  Future<PageResult<AppNotification>> list({int page = 0, int size = 20}) => _remote.list(page: page, size: size);

  @override
  Future<int> unreadCount() => _remote.unreadCount();

  @override
  Future<AppNotification> markAsRead(int notificationId) => _remote.markAsRead(notificationId);

  @override
  Future<void> markAllAsRead() => _remote.markAllAsRead();
}
