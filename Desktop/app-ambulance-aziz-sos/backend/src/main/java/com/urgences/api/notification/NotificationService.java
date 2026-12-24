package com.urgences.api.notification;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.time.ZoneOffset;
import java.util.List;

import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.urgences.api.appointment.domain.Appointment;
import com.urgences.api.common.ApiException;
import com.urgences.api.common.PageResponse;
import com.urgences.api.notification.domain.Notification;
import com.urgences.api.notification.domain.NotificationType;
import com.urgences.api.notification.domain.ScheduledReminder;
import com.urgences.api.notification.dto.NotificationDtos.NotificationResponse;
import com.urgences.api.user.User;

@Service
public class NotificationService {

    private final NotificationRepository notifications;
    private final ScheduledReminderRepository reminders;

    public NotificationService(NotificationRepository notifications, ScheduledReminderRepository reminders) {
        this.notifications = notifications;
        this.reminders = reminders;
    }

    @Transactional
    public Notification sendNotification(User user, Appointment appt, String title, String message, NotificationType type) {
        var notification = new Notification(user, appt, title, message, type);
        return notifications.save(notification);
    }

    @Transactional(readOnly = true)
    public PageResponse<NotificationResponse> listPatientNotifications(long userId, int page, int size) {
        var pageable = PageRequest.of(page, size);
        return PageResponse.of(notifications.findByUserIdOrderByCreatedAtDesc(userId, pageable), NotificationResponse::of);
    }

    @Transactional(readOnly = true)
    public long unreadCount(long userId) {
        return notifications.countByUserIdAndReadFalse(userId);
    }

    @Transactional
    public NotificationResponse markAsRead(long userId, long notificationId) {
        var notif = notifications.findByIdAndUserId(notificationId, userId)
            .orElseThrow(() -> ApiException.notFound("NOTIFICATION_NOT_FOUND", "Notification introuvable."));
        notif.markAsRead();
        return NotificationResponse.of(notifications.save(notif));
    }

    @Transactional
    public void markAllAsRead(long userId) {
        var page = notifications.findByUserIdOrderByCreatedAtDesc(userId, PageRequest.of(0, 100));
        page.getContent().forEach(Notification::markAsRead);
        notifications.saveAll(page.getContent());
    }

    @Transactional
    public void scheduleAppointmentReminders(Appointment appt) {
        // Annuler les rappels existants au préalable
        cancelAppointmentReminders(appt.getId());

        // Extraire l'heure de début du créneau (ex. "09:00 - 09:30" -> 09:00)
        LocalTime startTime = parseSlotStartTime(appt.getTimeSlot());
        LocalDate date = appt.getAppointmentDate();
        LocalDateTime appointmentDateTime = LocalDateTime.of(date, startTime);
        Instant appointmentInstant = appointmentDateTime.toInstant(ZoneOffset.UTC);

        Instant reminder24h = appointmentInstant.minus(java.time.Duration.ofHours(24));
        Instant reminder1h = appointmentInstant.minus(java.time.Duration.ofHours(1));

        Instant now = Instant.now();

        if (reminder24h.isAfter(now)) {
            reminders.save(new ScheduledReminder(appt, NotificationType.REMINDER_24H, reminder24h));
        }

        if (reminder1h.isAfter(now)) {
            reminders.save(new ScheduledReminder(appt, NotificationType.REMINDER_1H, reminder1h));
        }
    }

    @Transactional
    public void cancelAppointmentReminders(Long appointmentId) {
        List<ScheduledReminder> pending = reminders.findByAppointmentIdAndStatus(appointmentId, ScheduledReminder.Status.PENDING);
        pending.forEach(ScheduledReminder::cancel);
        reminders.saveAll(pending);
    }

    private static LocalTime parseSlotStartTime(String timeSlot) {
        try {
            if (timeSlot != null && timeSlot.contains("-")) {
                String start = timeSlot.split("-")[0].trim();
                return LocalTime.parse(start);
            }
        } catch (Exception e) {
        }
        return LocalTime.of(9, 0);
    }
}
