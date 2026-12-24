import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_provider.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../shared/models/page_result.dart';
import '../../data/datasources/notification_remote_data_source.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notification_repository.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  final service = NotificationServiceImpl();
  service.initialize();
  return service;
});

final notificationRemoteDataSourceProvider = Provider<NotificationRemoteDataSource>((ref) {
  return NotificationRemoteDataSourceImpl(ref.watch(dioProvider));
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(ref.watch(notificationRemoteDataSourceProvider));
});

final unreadNotificationCountProvider = FutureProvider<int>((ref) {
  return ref.watch(notificationRepositoryProvider).unreadCount();
});

final notificationListControllerProvider = AsyncNotifierProvider<
    NotificationListController, PageResult<AppNotification>>(
  NotificationListController.new,
);

class NotificationListController
    extends AsyncNotifier<PageResult<AppNotification>> {
  @override
  Future<PageResult<AppNotification>> build() async {
    final repo = ref.watch(notificationRepositoryProvider);
    return repo.list(page: 0, size: 20);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(notificationRepositoryProvider);
      final list = await repo.list(page: 0, size: 20);
      ref.invalidate(unreadNotificationCountProvider);
      return list;
    });
  }

  Future<void> markAsRead(int notificationId) async {
    final repo = ref.read(notificationRepositoryProvider);
    await repo.markAsRead(notificationId);
    ref.invalidate(unreadNotificationCountProvider);
    refresh();
  }

  Future<void> markAllAsRead() async {
    final repo = ref.read(notificationRepositoryProvider);
    await repo.markAllAsRead();
    ref.invalidate(unreadNotificationCountProvider);
    refresh();
  }
}
