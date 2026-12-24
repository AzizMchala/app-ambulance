import '../../domain/entities/app_notification.dart';

abstract class NotificationJson {
  static AppNotification fromJson(Map<String, Object?> json) {
    return AppNotification(
      id: (json['id']! as num).toInt(),
      userId: (json['userId']! as num).toInt(),
      appointmentId: json['appointmentId'] != null ? (json['appointmentId']! as num).toInt() : null,
      title: json['title']! as String,
      message: json['message']! as String,
      type: NotificationType.fromJson(json['type']! as String),
      isRead: json['isRead'] as bool? ?? json['read'] as bool? ?? false,
      createdAt: DateTime.parse(json['createdAt']! as String).toLocal(),
    );
  }
}
