package com.urgences.api.notification;

import java.time.Instant;
import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.urgences.api.notification.domain.ScheduledReminder;

public interface ScheduledReminderRepository extends JpaRepository<ScheduledReminder, Long> {

    List<ScheduledReminder> findByStatusAndScheduledTimeLessThanEqual(
        ScheduledReminder.Status status, Instant now
    );

    List<ScheduledReminder> findByAppointmentIdAndStatus(
        Long appointmentId, ScheduledReminder.Status status
    );
}
