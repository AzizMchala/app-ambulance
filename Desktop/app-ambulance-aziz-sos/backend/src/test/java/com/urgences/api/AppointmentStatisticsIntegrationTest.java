package com.urgences.api;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;

import java.time.LocalDate;
import java.time.Year;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import com.urgences.api.appointment.AppointmentService;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateAppointmentRequest;
import com.urgences.api.user.Role;
import com.urgences.api.user.User;
import com.urgences.api.user.UserRepository;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class AppointmentStatisticsIntegrationTest {

    @Autowired
    private AppointmentService appointmentService;

    @Autowired
    private UserRepository userRepository;

    private User patient;

    @BeforeEach
    void setUp() {
        patient = userRepository.save(new User("Stat Patient", "stat.patient@test.tn", "password123", Role.PATIENT));

        appointmentService.create(patient.getId(), new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(2), "09:00 - 09:30", "RDV Stat 1", null
        ));

        appointmentService.create(patient.getId(), new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Pédiatrie",
            LocalDate.now().plusDays(5), "10:00 - 10:30", "RDV Stat 2", null
        ));
    }

    @Test
    void testGetHospitalStatistics() {
        int currentYear = Year.now().getValue();
        var stats = appointmentService.getHospitalStatistics(1L, currentYear);

        assertNotNull(stats);
        assertEquals(2, stats.totalAppointments());
        assertEquals(2, stats.pendingAppointments());
        assertEquals(0, stats.confirmedAppointments());
        assertEquals(12, stats.monthlyBreakdown().size());
        assertEquals(currentYear, stats.selectedYear());
    }
}
