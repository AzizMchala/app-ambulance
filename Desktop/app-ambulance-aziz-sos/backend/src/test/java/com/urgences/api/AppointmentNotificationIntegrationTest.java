package com.urgences.api;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.LocalDate;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import com.urgences.api.appointment.AppointmentService;
import com.urgences.api.appointment.domain.AppointmentStatus;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateAppointmentRequest;
import com.urgences.api.notification.NotificationRepository;
import com.urgences.api.notification.NotificationService;
import com.urgences.api.notification.ScheduledReminderRepository;
import com.urgences.api.notification.domain.NotificationType;
import com.urgences.api.notification.domain.ScheduledReminder;
import com.urgences.api.user.Role;
import com.urgences.api.user.User;
import com.urgences.api.user.UserRepository;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class AppointmentNotificationIntegrationTest {

    @Autowired
    private AppointmentService appointmentService;

    @Autowired
    private NotificationService notificationService;

    @Autowired
    private NotificationRepository notificationRepository;

    @Autowired
    private ScheduledReminderRepository scheduledReminderRepository;

    @Autowired
    private UserRepository userRepository;

    private User patient;

    @BeforeEach
    void setUp() {
        patient = userRepository.save(new User("Patient Notif", "notif.patient@test.tn", "password123", Role.PATIENT));
    }

    @Test
    void testAcceptanceTriggersNotificationAndSchedulesReminders() {
        var createReq = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(3), "09:00 - 09:30",
            "Consultation cardiaque", null
        );

        var appt = appointmentService.create(patient.getId(), createReq);

        // Hôpital accepte la demande
        appointmentService.decideAppointment(appt.id(), AppointmentStatus.CONFIRMED, "Rendez-vous confirmé par secrétariat.");

        // Vérification création notification ACCEPTED
        var notifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(patient.getId(), org.springframework.data.domain.PageRequest.of(0, 10));
        assertEquals(1, notifs.getTotalElements());
        assertEquals(NotificationType.ACCEPTED, notifs.getContent().get(0).getType());

        // Vérification planification des rappels (24h et 1h)
        var pendingReminders = scheduledReminderRepository.findByAppointmentIdAndStatus(appt.id(), ScheduledReminder.Status.PENDING);
        assertTrue(pendingReminders.size() >= 1);
    }

    @Test
    void testRejectionTriggersNotificationAndCancelsReminders() {
        var createReq = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(3), "10:00 - 10:30",
            "Consultation pédiatrie", null
        );

        var appt = appointmentService.create(patient.getId(), createReq);

        // Hôpital refuse la demande
        appointmentService.decideAppointment(appt.id(), AppointmentStatus.REJECTED, "Médecin absent.");

        // Notification REJECTED
        var notifs = notificationRepository.findByUserIdOrderByCreatedAtDesc(patient.getId(), org.springframework.data.domain.PageRequest.of(0, 10));
        assertEquals(1, notifs.getTotalElements());
        assertEquals(NotificationType.REJECTED, notifs.getContent().get(0).getType());

        // Aucun rappel PENDING
        var pendingReminders = scheduledReminderRepository.findByAppointmentIdAndStatus(appt.id(), ScheduledReminder.Status.PENDING);
        assertEquals(0, pendingReminders.size());
    }
}
