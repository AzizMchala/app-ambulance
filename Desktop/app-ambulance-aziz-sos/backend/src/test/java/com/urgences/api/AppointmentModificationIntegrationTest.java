package com.urgences.api;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.time.LocalDate;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import com.urgences.api.appointment.AppointmentRepository;
import com.urgences.api.appointment.AppointmentService;
import com.urgences.api.appointment.domain.Appointment;
import com.urgences.api.appointment.domain.ModificationStatus;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateAppointmentRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateModificationRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.ReviewModificationRequest;
import com.urgences.api.common.ApiException;
import com.urgences.api.user.Role;
import com.urgences.api.user.User;
import com.urgences.api.user.UserRepository;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class AppointmentModificationIntegrationTest {

    @Autowired
    private AppointmentService appointmentService;

    @Autowired
    private AppointmentRepository appointmentRepository;

    @Autowired
    private UserRepository userRepository;

    private User patient;

    @BeforeEach
    void setUp() {
        patient = userRepository.save(new User("Test Patient", "patient.mod@test.tn", "password123", Role.PATIENT));
    }

    @Test
    void testModificationWorkflowApproveAndReject() {
        var createReq = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(5), "09:00 - 09:30",
            "Consultation initiale", "Info"
        );

        var apptResponse = appointmentService.create(patient.getId(), createReq);
        assertNotNull(apptResponse.id());

        // 1. Soumission d'une demande de modification
        var modReq = new CreateModificationRequest(
            LocalDate.now().plusDays(6), "10:00 - 10:30",
            "Demande de décalage motif", "Message patient"
        );

        var modResponse = appointmentService.createModificationRequest(patient.getId(), apptResponse.id(), modReq);
        assertEquals(ModificationStatus.PENDING, modResponse.status());

        // 2. Le rendez-vous d'origine reste inchangé en attente
        var origAppt = appointmentRepository.findById(apptResponse.id()).orElseThrow();
        assertEquals("09:00 - 09:30", origAppt.getTimeSlot());

        // 3. Soumettre une 2ème demande de modification est rejeté (409)
        assertThrows(ApiException.class, () -> 
            appointmentService.createModificationRequest(patient.getId(), apptResponse.id(), modReq)
        );

        // 4. L'hôpital approuve
        var reviewReq = new ReviewModificationRequest(true, "Approuvé par secrétariat");
        var reviewed = appointmentService.reviewModificationRequest(modResponse.id(), reviewReq);
        assertEquals(ModificationStatus.APPROVED, reviewed.status());

        // 5. Le rendez-vous d'origine a été mis à jour atomiquement
        var updatedAppt = appointmentRepository.findById(apptResponse.id()).orElseThrow();
        assertEquals("10:00 - 10:30", updatedAppt.getTimeSlot());
        assertEquals(LocalDate.now().plusDays(6), updatedAppt.getAppointmentDate());
    }
}
