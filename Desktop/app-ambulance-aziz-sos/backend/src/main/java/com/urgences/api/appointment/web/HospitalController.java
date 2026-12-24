package com.urgences.api.appointment.web;

import java.time.LocalDate;
import java.util.List;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.urgences.api.appointment.AppointmentService;
import com.urgences.api.appointment.dto.AppointmentDtos.HospitalResponse;
import com.urgences.api.appointment.dto.AppointmentDtos.TimeSlotResponse;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

@RestController
@RequestMapping("/api/hospitals")
@Tag(name = "E4 — Établissements et Créneaux")
public class HospitalController {

    private final AppointmentService appointmentService;

    public HospitalController(AppointmentService appointmentService) {
        this.appointmentService = appointmentService;
    }

    @GetMapping
    @Operation(summary = "Liste des établissements hospitaliers disponibles")
    public List<HospitalResponse> getHospitals() {
        return appointmentService.getHospitals();
    }

    @GetMapping("/{hospitalId}/slots")
    @Operation(summary = "Créneaux horaires disponibles pour un hôpital, un service et une date")
    public List<TimeSlotResponse> getAvailableSlots(
            @PathVariable Long hospitalId,
            @RequestParam(required = false) String department,
            @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return appointmentService.getAvailableSlots(hospitalId, department, date);
    }
}
