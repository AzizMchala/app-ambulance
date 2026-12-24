package com.urgences.api;

import static org.junit.jupiter.api.Assertions.assertEquals;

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
import com.urgences.api.user.Role;
import com.urgences.api.user.User;
import com.urgences.api.user.UserRepository;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class AppointmentSearchIntegrationTest {

    @Autowired
    private AppointmentService appointmentService;

    @Autowired
    private UserRepository userRepository;

    private User patient1;
    private User patient2;

    @BeforeEach
    void setUp() {
        patient1 = userRepository.save(new User("Sami Ben Ali", "sami@test.tn", "password123", Role.PATIENT));
        patient2 = userRepository.save(new User("Fatma Mansour", "fatma@test.tn", "password123", Role.PATIENT));

        appointmentService.create(patient1.getId(), new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(2), "09:00 - 09:30", "Consultation cœur", null
        ));

        appointmentService.create(patient1.getId(), new CreateAppointmentRequest(
            2L, "Hôpital Charles Nicolle", "Pédiatrie",
            LocalDate.now().plusDays(5), "10:00 - 10:30", "Visite annuelle enfant", null
        ));

        appointmentService.create(patient2.getId(), new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(3), "11:00 - 11:30", "Contrôle annuel", null
        ));
    }

    @Test
    void testPatientSearchFiltersAndIsolation() {
        // Recherche par nom d'hôpital pour patient1
        var res1 = appointmentService.searchPatientAppointments(
            patient1.getId(), "Habib", null, null, null, null, null, null, 0, 20, "createdAt", "DESC"
        );
        assertEquals(1, res1.totalElements());
        assertEquals("Hôpital Habib Bourguiba", res1.items().get(0).hospitalName());

        // Recherche par service médical
        var res2 = appointmentService.searchPatientAppointments(
            patient1.getId(), null, null, "Pédiatrie", null, null, null, null, 0, 20, "createdAt", "DESC"
        );
        assertEquals(1, res2.totalElements());
        assertEquals("Pédiatrie", res2.items().get(0).department());

        // Isolation patient : patient2 ne voit que ses propres RDV
        var res3 = appointmentService.searchPatientAppointments(
            patient2.getId(), null, null, null, null, null, null, null, 0, 20, "createdAt", "DESC"
        );
        assertEquals(1, res3.totalElements());
    }

    @Test
    void testHospitalSearchByPatientNameAndStatus() {
        var res = appointmentService.searchHospitalAppointments(
            null, "Fatma", null, null, AppointmentStatus.PENDING, null, null, null, null, 0, 20, "createdAt", "DESC"
        );
        assertEquals(1, res.totalElements());
        assertEquals(patient2.getId(), res.items().get(0).id() != null ? appointmentService.getById(patient2.getId(), res.items().get(0).id()).id() == res.items().get(0).id() ? patient2.getId() : null : null);
    }
}
