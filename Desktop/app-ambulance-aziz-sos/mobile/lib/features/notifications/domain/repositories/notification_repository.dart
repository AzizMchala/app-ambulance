import '../../../../shared/models/page_result.dart';
import '../entities/app_notification.dart';

abstract class NotificationRepository {
  /// Récupère la liste des notifications du patient.
  Future<PageResult<AppNotification>> list({int page = 0, int size = 20});

  /// Récupère le nombre de notifications non lues.
  Future<int> unreadCount();

  /// Marque une notification comme lue.
  Future<AppNotification> markAsRead(int notificationId);

  /// Marque toutes les notifications comme lues.
  Future<void> markAllAsRead();
}
