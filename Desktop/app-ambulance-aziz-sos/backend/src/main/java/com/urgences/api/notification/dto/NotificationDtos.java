package com.urgences.api.notification.dto;

import java.time.Instant;

import com.urgences.api.notification.domain.Notification;
import com.urgences.api.notification.domain.NotificationType;

public abstract class NotificationDtos {

    public record NotificationResponse(
        Long id,
        Long userId,
        Long appointmentId,
        String title,
        String message,
        NotificationType type,
        boolean isRead,
        Instant createdAt
    ) {
        public static NotificationResponse of(Notification n) {
            return new NotificationResponse(
                n.getId(),
                n.getUser().getId(),
                n.getAppointment() != null ? n.getAppointment().getId() : null,
                n.getTitle(),
                n.getMessage(),
                n.getType(),
                n.isRead(),
                n.getCreatedAt()
            );
        }
    }

    public record UnreadCountResponse(
        long unreadCount
    ) {
    }
}
