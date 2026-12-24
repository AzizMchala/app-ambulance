package com.urgences.api.notification;

import java.time.Instant;

import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.urgences.api.appointment.domain.AppointmentStatus;
import com.urgences.api.notification.domain.NotificationType;
import com.urgences.api.notification.domain.ScheduledReminder;

@Service
@EnableScheduling
public class ReminderSchedulerService {

    private final ScheduledReminderRepository reminders;
    private final NotificationService notificationService;

    public ReminderSchedulerService(ScheduledReminderRepository reminders, NotificationService notificationService) {
        this.reminders = reminders;
        this.notificationService = notificationService;
    }

    @Scheduled(fixedRate = 60000) // Exécuté chaque minute
    @Transactional
    public void processDueReminders() {
        var now = Instant.now();
        var dueReminders = reminders.findByStatusAndScheduledTimeLessThanEqual(ScheduledReminder.Status.PENDING, now);

        for (ScheduledReminder reminder : dueReminders) {
            var appt = reminder.getAppointment();

            // Ne distribuer le rappel QUE si le rendez-vous est toujours confirmé / accepté !
            if (appt != null && appt.getStatus() == AppointmentStatus.CONFIRMED) {
                String title;
                String message;

                if (reminder.getReminderType() == NotificationType.REMINDER_24H) {
                    title = "Rappel : Rendez-vous demain";
                    message = "Rappel : Votre rendez-vous à " + appt.getHospitalName() + " (" + appt.getDepartment() +
                              ") est prévu demain à " + appt.getTimeSlot() + ". N'oubliez pas votre rendez-vous !";
                } else {
                    title = "Rappel : Rendez-vous dans 1 heure";
                    message = "Rappel : Votre rendez-vous à " + appt.getHospitalName() + " est dans une heure (" +
                              appt.getTimeSlot() + "). Veuillez vous préparer !";
                }

                notificationService.sendNotification(
                    appt.getPatient(), appt, title, message, reminder.getReminderType()
                );
                reminder.markSent();
            } else {
                reminder.cancel();
            }
            reminders.save(reminder);
        }
    }
}
