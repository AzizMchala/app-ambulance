package com.urgences.api.appointment.web;

import java.time.LocalDate;
import java.util.List;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.urgences.api.appointment.AppointmentService;
import com.urgences.api.appointment.domain.AppointmentStatus;
import com.urgences.api.appointment.dto.AppointmentDtos.AppointmentResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.BlockSlotRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.BlockedSlotResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.DecisionRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.HospitalResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.HospitalScheduleRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.HospitalStatisticsResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.ModificationResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.ReviewModificationRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.VerifyQrRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.VerifyQrResponse;
import com.urgences.api.common.CurrentUser;
import com.urgences.api.common.PageResponse;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/responder/appointments")
@Tag(name = "E4 — Rendez-vous (Espace Hôpital)")
public class ResponderAppointmentController {

    private final AppointmentService appointmentService;

    public ResponderAppointmentController(AppointmentService appointmentService) {
        this.appointmentService = appointmentService;
    }

    @GetMapping
    @Operation(summary = "Recherche et filtres des rendez-vous côté hôpital")
    public PageResponse<AppointmentResponse> searchHospitalAppointments(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Long hospitalId,
            @RequestParam(required = false) String patientName,
            @RequestParam(required = false) String search,
            @RequestParam(required = false) String department,
            @RequestParam(required = false) AppointmentStatus status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate,
            @RequestParam(required = false) String timeSlot,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(defaultValue = "createdAt") String sortBy,
            @RequestParam(defaultValue = "DESC") String sortOrder) {
        return appointmentService.searchHospitalAppointments(
            hospitalId, patientName, search, department, status, date, startDate, endDate, timeSlot, page, size, sortBy, sortOrder
        );
    }

    @PostMapping("/{id}/decision")
    @Operation(summary = "Accepter ou refuser une nouvelle demande de rendez-vous")
    public ResponseEntity<AppointmentResponse> decideAppointment(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable long id,
            @Valid @RequestBody DecisionRequest body) {
        return ResponseEntity.ok(appointmentService.decideAppointment(id, body.status(), body.message()));
    }

    @GetMapping("/statistics")
    @Operation(summary = "Statistiques et tableau de bord annuel des rendez-vous pour l'hôpital")
    public HospitalStatisticsResponse getStatistics(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Long hospitalId,
            @RequestParam(required = false) Integer year) {
        return appointmentService.getHospitalStatistics(hospitalId, year);
    }

    @GetMapping("/modifications")
    @Operation(summary = "Demandes de modification en attente de validation hôpital")
    public PageResponse<ModificationResponse> listPendingModifications(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Long hospitalId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return appointmentService.listHospitalPendingModifications(hospitalId, page, size);
    }

    @PostMapping("/modifications/{id}/review")
    @Operation(summary = "Approuver ou refuser une demande de modification")
    public ResponseEntity<ModificationResponse> reviewModification(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable long id,
            @Valid @RequestBody ReviewModificationRequest body) {
        return ResponseEntity.ok(appointmentService.reviewModificationRequest(id, body));
    }

    // =========================================================================
    // VÉRIFICATION PASS QR CODE & ACCUEIL HÔPITAL (CHECK-IN)
    // =========================================================================

    @PostMapping("/verify-qr")
    @Operation(summary = "Vérifier la validité d'un Pass QR scanné à l'accueil")
    public ResponseEntity<VerifyQrResponse> verifyQr(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Long staffHospitalId,
            @Valid @RequestBody VerifyQrRequest body) {
        return ResponseEntity.ok(appointmentService.verifyQrCode(body.token(), staffHospitalId));
    }

    @PostMapping("/{id}/check-in")
    @Operation(summary = "Valider l'arrivée du patient (Check-in d'accueil)")
    public ResponseEntity<VerifyQrResponse> checkIn(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable long id,
            @RequestParam(required = false) Long staffHospitalId) {
        return ResponseEntity.ok(appointmentService.checkInAppointment(id, CurrentUser.id(jwt), staffHospitalId));
    }

    // =========================================================================
    // GESTION DES PLAGES HORAIRES ET BLOCAGE DE CRÉNEAUX
    // =========================================================================

    @PutMapping("/hospitals/{hospitalId}/schedule")
    @Operation(summary = "Configurer la plage horaire et la durée des créneaux de l'hôpital")
    public ResponseEntity<HospitalResponse> updateSchedule(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable Long hospitalId,
            @Valid @RequestBody HospitalScheduleRequest body) {
        return ResponseEntity.ok(appointmentService.updateHospitalSchedule(hospitalId, body));
    }

    @PostMapping("/hospitals/blocked-slots")
    @Operation(summary = "Bloquer une date ou un créneau horaire spécifique")
    public ResponseEntity<BlockedSlotResponse> blockSlot(
            @AuthenticationPrincipal Jwt jwt,
            @Valid @RequestBody BlockSlotRequest body) {
        return ResponseEntity.ok(appointmentService.blockSlot(body));
    }

    @GetMapping("/hospitals/{hospitalId}/blocked-slots")
    @Operation(summary = "Liste des créneaux bloqués par l'hôpital")
    public List<BlockedSlotResponse> getBlockedSlots(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable Long hospitalId) {
        return appointmentService.getBlockedSlots(hospitalId);
    }

    @DeleteMapping("/hospitals/blocked-slots/{id}")
    @Operation(summary = "Débloquer une date ou un créneau horaire")
    public ResponseEntity<Void> unblockSlot(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable Long id) {
        appointmentService.unblockSlot(id);
        return ResponseEntity.noContent().build();
    }
}
