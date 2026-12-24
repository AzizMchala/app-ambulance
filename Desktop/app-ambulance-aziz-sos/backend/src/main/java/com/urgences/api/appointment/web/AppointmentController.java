package com.urgences.api.appointment.web;

import java.net.URI;
import java.time.LocalDate;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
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
import com.urgences.api.appointment.dto.AppointmentDtos.CreateAppointmentRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.CreateModificationRequest;
import com.urgences.api.appointment.dto.AppointmentDtos.ModificationResponse;
import com.urgences.api.common.CurrentUser;
import com.urgences.api.common.PageResponse;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;

@RestController
@RequestMapping("/api/appointments")
@Tag(name = "E4 — Rendez-vous (Patient)")
public class AppointmentController {

    private final AppointmentService appointmentService;

    public AppointmentController(AppointmentService appointmentService) {
        this.appointmentService = appointmentService;
    }

    @PostMapping
    @Operation(summary = "Demander un rendez-vous hospitalier")
    public ResponseEntity<AppointmentResponse> create(
            @AuthenticationPrincipal Jwt jwt,
            @Valid @RequestBody CreateAppointmentRequest body) {
        var created = appointmentService.create(CurrentUser.id(jwt), body);
        return ResponseEntity.created(URI.create("/api/appointments/" + created.id())).body(created);
    }

    @GetMapping
    @Operation(summary = "Mes rendez-vous hospitaliers avec recherche et filtres avancés")
    public PageResponse<AppointmentResponse> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) String search,
            @RequestParam(required = false) Long hospitalId,
            @RequestParam(required = false) String department,
            @RequestParam(required = false) AppointmentStatus status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(defaultValue = "createdAt") String sortBy,
            @RequestParam(defaultValue = "DESC") String sortOrder) {
        return appointmentService.searchPatientAppointments(
            CurrentUser.id(jwt), search, hospitalId, department, status, date, startDate, endDate, page, size, sortBy, sortOrder
        );
    }

    @GetMapping("/my")
    @Operation(summary = "Alias pour mes rendez-vous hospitaliers (/my)")
    public PageResponse<AppointmentResponse> listMy(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) String search,
            @RequestParam(required = false) Long hospitalId,
            @RequestParam(required = false) String department,
            @RequestParam(required = false) AppointmentStatus status,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size,
            @RequestParam(defaultValue = "createdAt") String sortBy,
            @RequestParam(defaultValue = "DESC") String sortOrder) {
        return list(jwt, search, hospitalId, department, status, date, startDate, endDate, page, size, sortBy, sortOrder);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Détail d'un rendez-vous")
    public AppointmentResponse get(@AuthenticationPrincipal Jwt jwt, @PathVariable long id) {
        return appointmentService.getById(CurrentUser.id(jwt), id);
    }

    @PutMapping("/{id}")
    @Operation(summary = "Modifier une demande de rendez-vous en attente")
    public AppointmentResponse update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable long id,
            @Valid @RequestBody CreateAppointmentRequest body) {
        return appointmentService.update(CurrentUser.id(jwt), id, body);
    }

    @PostMapping("/{id}/cancel")
    @Operation(summary = "Annuler un rendez-vous")
    public ResponseEntity<AppointmentResponse> cancel(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable long id) {
        return ResponseEntity.ok(appointmentService.cancel(CurrentUser.id(jwt), id));
    }

    // =========================================================================
    // MODIFICATION REQUEST WORKFLOW (PATIENT)
    // =========================================================================

    @PostMapping("/{id}/modifications")
    @Operation(summary = "Demander la modification d'un rendez-vous (soumis à validation hôpital)")
    public ResponseEntity<ModificationResponse> requestModification(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable long id,
            @Valid @RequestBody CreateModificationRequest body) {
        var created = appointmentService.createModificationRequest(CurrentUser.id(jwt), id, body);
        return ResponseEntity.created(URI.create("/api/appointments/modifications/" + created.id())).body(created);
    }

    @GetMapping("/modifications")
    @Operation(summary = "Liste de mes demandes de modification de rendez-vous")
    public PageResponse<ModificationResponse> listModifications(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return appointmentService.listPatientModifications(CurrentUser.id(jwt), page, size);
    }
}
