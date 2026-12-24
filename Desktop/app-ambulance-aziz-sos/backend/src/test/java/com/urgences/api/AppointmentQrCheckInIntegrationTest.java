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
import com.urgences.api.appointment.domain.AppointmentStatus;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateAppointmentRequest;
import com.urgences.api.common.ApiException;
import com.urgences.api.user.Role;
import com.urgences.api.user.User;
import com.urgences.api.user.UserRepository;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class AppointmentQrCheckInIntegrationTest {

    @Autowired
    private AppointmentService appointmentService;

    @Autowired
    private UserRepository userRepository;

    private User patient;
    private User staff;

    @BeforeEach
    void setUp() {
        patient = userRepository.save(new User("Patient QR", "patient.qr@test.tn", "password123", Role.PATIENT));
        staff = userRepository.save(new User("Staff Hopital", "staff.qr@test.tn", "password123", Role.RESPONDER));
    }

    @Test
    void testQrTokenGeneratedOnAcceptanceAndCheckInProcess() {
        var createReq = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(2), "10:00 - 10:30", "RDV Test QR", null
        );

        var apptResponse = appointmentService.create(patient.getId(), createReq);

        // Au stade PENDING : pas de token QR
        var apptPending = appointmentService.getById(patient.getId(), apptResponse.id());
        org.junit.jupiter.api.Assertions.assertNull(apptPending.qrToken());

        // L'hôpital confirme le rendez-vous
        var confirmedAppt = appointmentService.decideAppointment(apptResponse.id(), AppointmentStatus.CONFIRMED, "Confirmé !");
        org.junit.jupiter.api.Assertions.assertNotNull(confirmedAppt.qrToken());

        // Le staff de l'hôpital scanne et vérifie le QR Code
        var verified = appointmentService.verifyQrCode(confirmedAppt.qrToken(), 1L);
        assertEquals(confirmedAppt.id(), verified.id());
        assertFalse(verified.checkedIn());

        // Effectuer le Check-in à l'accueil
        var checkedIn = appointmentService.checkInAppointment(confirmedAppt.id(), staff.getId(), 1L);
        org.junit.jupiter.api.Assertions.assertTrue(checkedIn.checkedIn());

        // Un deuxième check-in sur le même rendez-vous doit lever une ApiException 409
        try {
            appointmentService.checkInAppointment(confirmedAppt.id(), staff.getId(), 1L);
            org.junit.jupiter.api.Assertions.fail("Devrait échouer avec 409 ALREADY_CHECKED_IN");
        } catch (ApiException e) {
            assertEquals(409, e.status().value());
            assertEquals("ALREADY_CHECKED_IN", e.code());
        }
    }

    @Test
    void testWrongHospitalCannotVerifyAppointment() {
        var createReq = new CreateAppointmentRequest(
            1L, "Hôpital Habib Bourguiba", "Cardiologie",
            LocalDate.now().plusDays(2), "11:00 - 11:30", "RDV Inter-Hopital", null
        );

        var apptResponse = appointmentService.create(patient.getId(), createReq);
        var confirmedAppt = appointmentService.decideAppointment(apptResponse.id(), AppointmentStatus.CONFIRMED, "Confirmé !");

        // Staff de l'hôpital 2 tente de scanner un QR Pass appartenant à l'hôpital 1
        try {
            appointmentService.verifyQrCode(confirmedAppt.qrToken(), 2L);
            org.junit.jupiter.api.Assertions.fail("Devrait échouer avec 403 FORBIDDEN");
        } catch (ApiException e) {
            assertEquals(403, e.status().value());
            assertEquals("WRONG_HOSPITAL", e.code());
        }
    }
}
