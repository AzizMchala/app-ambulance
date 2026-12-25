import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/shared/models/page_result.dart';
import 'package:urgences_medicales/features/notifications/domain/entities/app_notification.dart';
import 'package:urgences_medicales/features/notifications/domain/repositories/notification_repository.dart';
import 'package:urgences_medicales/features/notifications/data/datasources/notification_remote_data_source.dart';

/// Dépôt en mémoire, pour les tests uniquement.
class FakeNotificationRepository implements NotificationRepository {
  FakeNotificationRepository(this._remoteDataSource, {bool useMockFallback = true})
      : _useMockFallback = useMockFallback;

  final NotificationRemoteDataSource _remoteDataSource;
  final bool _useMockFallback;

  final List<AppNotification> _mockStore = _initialMockNotifications();

  static List<AppNotification> _initialMockNotifications() {
    final now = DateTime.now();
    return [
      AppNotification(
        id: 1,
        userId: 1,
        appointmentId: 101,
        title: 'Rendez-vous accepté !',
        message: 'Bonne nouvelle ! Hôpital Habib Bourguiba a accepté votre rendez-vous pour le 28/11 à 09:00 - 09:30.',
        type: NotificationType.accepted,
        isRead: false,
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
      AppNotification(
        id: 2,
        userId: 1,
        appointmentId: 101,
        title: 'Rappel : Rendez-vous demain',
        message: 'Votre rendez-vous à Hôpital Habib Bourguiba (Cardiologie) est prévu demain à 09:00 - 09:30. N\'oubliez pas votre rendez-vous !',
        type: NotificationType.reminder24h,
        isRead: true,
        createdAt: now.subtract(const Duration(days: 1)),
      ),
    ];
  }

  @override
  Future<PageResult<AppNotification>> list({int page = 0, int size = 20}) async {
    try {
      return await _remoteDataSource.list(page: page, size: size);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final start = page * size;
        final slice = _mockStore.skip(start).take(size).toList();
        return PageResult(
          items: slice,
          page: page,
          size: size,
          totalElements: _mockStore.length,
          totalPages: (_mockStore.length / size).ceil(),
        );
      }
      rethrow;
    }
  }

  @override
  Future<int> unreadCount() async {
    try {
      return await _remoteDataSource.unreadCount();
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        return _mockStore.where((n) => !n.isRead).length;
      }
      rethrow;
    }
  }

  @override
  Future<AppNotification> markAsRead(int notificationId) async {
    try {
      return await _remoteDataSource.markAsRead(notificationId);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final index = _mockStore.indexWhere((n) => n.id == notificationId);
        if (index != -1) {
          _mockStore[index] = _mockStore[index].copyWith(isRead: true);
          return _mockStore[index];
        }
        throw const NotFoundFailure();
      }
      rethrow;
    }
  }

  @override
  Future<void> markAllAsRead() async {
    try {
      await _remoteDataSource.markAllAsRead();
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        for (var i = 0; i < _mockStore.length; i++) {
          _mockStore[i] = _mockStore[i].copyWith(isRead: true);
        }
        return;
      }
      rethrow;
    }
  }
}
