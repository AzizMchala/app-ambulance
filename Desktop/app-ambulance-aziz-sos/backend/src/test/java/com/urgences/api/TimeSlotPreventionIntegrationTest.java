package com.urgences.api;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;

import java.time.LocalDate;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import com.urgences.api.appointment.AppointmentService;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateAppointmentRequest;
import com.urgences.api.common.ApiException;
import com.urgences.api.user.Role;
import com.urgences.api.user.User;
import com.urgences.api.user.UserRepository;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class TimeSlotPreventionIntegrationTest {

    @Autowired
    private AppointmentService appointmentService;

    @Autowired
    private UserRepository userRepository;

    private User patient1;
    private User patient2;

    @BeforeEach
    void setUp() {
        patient1 = userRepository.save(new User("Patient Un", "p1.slot@test.tn", "password123", Role.PATIENT));
        patient2 = userRepository.save(new User("Patient Deux", "p2.slot@test.tn", "password123", Role.PATIENT));
    }

    @Test
    void testDoubleBookingPreventionSameDepartment() {
        var date = LocalDate.now().plusDays(4);

        var req1 = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            date, "09:00 - 09:30", "Consultation 1", null
        );

        // Premier patient réserve le créneau avec succès
        var appt1 = appointmentService.create(patient1.getId(), req1);
        assertEquals("09:00 - 09:30", appt1.timeSlot());

        // Deuxième patient tente de réserver EXACTEMENT le même créneau dans le même service
        try {
            appointmentService.create(patient2.getId(), req1);
            org.junit.jupiter.api.Assertions.fail("Devrait lever une ApiException 409");
        } catch (ApiException e) {
            assertEquals(409, e.status().value());
            assertEquals("APPOINTMENT_SLOT_TAKEN", e.code());
        }

        // Vérification dans la liste des créneaux disponibles que "09:00 - 09:30" est marqué isAvailable = false
        var slots = appointmentService.getAvailableSlots(1L, "Cardiologie", date);
        var slot0900 = slots.stream().filter(s -> s.slot().equals("09:00 - 09:30")).findFirst().orElseThrow();
        assertFalse(slot0900.isAvailable());
    }

    @Test
    void testIndependentDepartmentSchedulesInSameHospital() {
        var date = LocalDate.now().plusDays(4);

        var reqCardio = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            date, "09:00 - 09:30", "Consultation Cardio", null
        );

        var reqPediatrie = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Pédiatrie",
            date, "09:00 - 09:30", "Consultation Pédiatrie", null
        );

        // Réservation en Cardiologie
        appointmentService.create(patient1.getId(), reqCardio);

        // La réservation en Pédiatrie sur le même créneau horaire DOIT RÉUSSIR (services indépendants)
        var apptPediatrie = appointmentService.create(patient2.getId(), reqPediatrie);
        assertEquals("09:00 - 09:30", apptPediatrie.timeSlot());
    }
}
