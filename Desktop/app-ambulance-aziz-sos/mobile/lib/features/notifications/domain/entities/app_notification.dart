import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import '../../../../shared/widgets/status_pill.dart';

enum NotificationType {
  accepted('ACCEPTED'),
  rejected('REJECTED'),
  reminder24h('REMINDER_24H'),
  reminder1h('REMINDER_1H'),
  modificationApproved('MODIFICATION_APPROVED'),
  modificationRejected('MODIFICATION_REJECTED');

  const NotificationType(this.jsonValue);

  final String jsonValue;

  static NotificationType fromJson(String value) {
    return NotificationType.values.firstWhere(
      (t) => t.jsonValue.toUpperCase() == value.toUpperCase(),
      orElse: () => NotificationType.accepted,
    );
  }

  StatusTone get tone => switch (this) {
        NotificationType.accepted => StatusTone.success,
        NotificationType.rejected => StatusTone.danger,
        NotificationType.reminder24h => StatusTone.info,
        NotificationType.reminder1h => StatusTone.warning,
        NotificationType.modificationApproved => StatusTone.success,
        NotificationType.modificationRejected => StatusTone.danger,
      };

  IconData get icon => switch (this) {
        NotificationType.accepted => PhosphorIconsLight.checkCircle,
        NotificationType.rejected => PhosphorIconsLight.xCircle,
        NotificationType.reminder24h => PhosphorIconsLight.clock,
        NotificationType.reminder1h => PhosphorIconsLight.bell,
        NotificationType.modificationApproved => PhosphorIconsLight.gitDiff,
        NotificationType.modificationRejected => PhosphorIconsLight.x,
      };
}

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    this.appointmentId,
    required this.title,
    required this.message,
    required this.type,
    required this.isRead,
    required this.createdAt,
  });

  final int id;
  final int userId;
  final int? appointmentId;
  final String title;
  final String message;
  final NotificationType type;
  final bool isRead;
  final DateTime createdAt;

  AppNotification copyWith({
    int? id,
    int? userId,
    int? appointmentId,
    String? title,
    String? message,
    NotificationType? type,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return AppNotification(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      appointmentId: appointmentId ?? this.appointmentId,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
