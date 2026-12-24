package com.urgences.api.appointment.dto;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

import com.urgences.api.appointment.domain.Appointment;
import com.urgences.api.appointment.domain.AppointmentModificationRequest;
import com.urgences.api.appointment.domain.AppointmentStatus;
import com.urgences.api.appointment.domain.Hospital;
import com.urgences.api.appointment.domain.ModificationStatus;

import jakarta.validation.constraints.FutureOrPresent;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public abstract class AppointmentDtos {

    public record HospitalResponse(
        Long id,
        String name,
        String address,
        String city,
        String phone,
        String department,
        List<Integer> availableDays
    ) {
        public static HospitalResponse of(Hospital h) {
            return new HospitalResponse(
                h.getId(),
                h.getName(),
                h.getAddress(),
                h.getCity(),
                h.getPhone(),
                h.getDepartment(),
                h.getParsedAvailableDays()
            );
        }
    }

    public record TimeSlotResponse(
        String slot,
        boolean isAvailable
    ) {
    }

    public record CreateAppointmentRequest(
        @NotNull(message = "hospitalId obligatoire")
        Long hospitalId,

        @NotBlank(message = "hospitalName obligatoire")
        String hospitalName,

        @NotBlank(message = "department obligatoire")
        String department,

        @NotNull(message = "appointmentDate obligatoire")
        @FutureOrPresent(message = "La date doit être aujourd'hui ou dans le futur")
        LocalDate appointmentDate,

        @NotBlank(message = "timeSlot obligatoire")
        String timeSlot,

        @NotBlank(message = "reason obligatoire")
        @Size(min = 5, message = "Le motif doit contenir au moins 5 caractères")
        String reason,

        String additionalInfo
    ) {
    }

    public record AppointmentResponse(
        Long id,
        Long hospitalId,
        String hospitalName,
        String department,
        LocalDate appointmentDate,
        String timeSlot,
        String reason,
        String additionalInfo,
        AppointmentStatus status,
        String decisionMessage,
        String qrToken,
        boolean checkedIn,
        Instant checkedInAt,
        Instant createdAt,
        Instant updatedAt
    ) {
        public static AppointmentResponse of(Appointment a) {
            return new AppointmentResponse(
                a.getId(),
                a.getHospitalId(),
                a.getHospitalName(),
                a.getDepartment(),
                a.getAppointmentDate(),
                a.getTimeSlot(),
                a.getReason(),
                a.getAdditionalInfo(),
                a.getStatus(),
                a.getDecisionMessage(),
                a.getQrToken(),
                a.isCheckedIn(),
                a.getCheckedInAt(),
                a.getCreatedAt(),
                a.getUpdatedAt()
            );
        }
    }

    public record VerifyQrRequest(
        @NotBlank(message = "token QR obligatoire")
        String token
    ) {}

    public record VerifyQrResponse(
        Long id,
        String patientName,
        Long hospitalId,
        String hospitalName,
        String department,
        LocalDate appointmentDate,
        String timeSlot,
        String reason,
        AppointmentStatus status,
        boolean checkedIn,
        Instant checkedInAt
    ) {
        public static VerifyQrResponse of(Appointment a) {
            return new VerifyQrResponse(
                a.getId(),
                a.getPatient().getFullName(),
                a.getHospitalId(),
                a.getHospitalName(),
                a.getDepartment(),
                a.getAppointmentDate(),
                a.getTimeSlot(),
                a.getReason(),
                a.getStatus(),
                a.isCheckedIn(),
                a.getCheckedInAt()
            );
        }
    }

    public record DecisionRequest(
        @NotNull(message = "status obligatoire")
        AppointmentStatus status,
        String message
    ) {}

    public record CreateModificationRequest(
        @NotNull(message = "newDate obligatoire")
        @FutureOrPresent
        LocalDate newDate,

        @NotBlank(message = "newTimeSlot obligatoire")
        String newTimeSlot,

        @NotBlank(message = "newReason obligatoire")
        @Size(min = 5)
        String newReason,

        String patientMessage
    ) {}

    public record ReviewModificationRequest(
        @NotNull(message = "approved obligatoire")
        Boolean approved,

        String hospitalResponse
    ) {}

    public record ModificationResponse(
        Long id,
        Long appointmentId,
        Long patientId,
        Long hospitalId,
        String hospitalName,
        LocalDate oldDate,
        String oldTimeSlot,
        String oldReason,
        LocalDate newDate,
        String newTimeSlot,
        String newReason,
        String patientMessage,
        ModificationStatus status,
        String hospitalResponse,
        Instant createdAt,
        Instant reviewedAt
    ) {
        public static ModificationResponse of(AppointmentModificationRequest m) {
            return new ModificationResponse(
                m.getId(),
                m.getAppointment().getId(),
                m.getPatient().getId(),
                m.getHospitalId(),
                m.getHospitalName(),
                m.getOldDate(),
                m.getOldTimeSlot(),
                m.getOldReason(),
                m.getNewDate(),
                m.getNewTimeSlot(),
                m.getNewReason(),
                m.getPatientMessage(),
                m.getStatus(),
                m.getHospitalResponse(),
                m.getCreatedAt(),
                m.getReviewedAt()
            );
        }
    }

    public record MonthlyCount(
        int month,
        long count
    ) {}

    public record HospitalStatisticsResponse(
        long totalAppointments,
        long confirmedAppointments,
        long pendingAppointments,
        long cancelledAppointments,
        long rejectedAppointments,
        long completedAppointments,
        int selectedYear,
        int peakMonth,
        double monthlyAverage,
        List<MonthlyCount> monthlyBreakdown
    ) {}

    public record HospitalScheduleRequest(
        String workingHoursStart,
        String workingHoursEnd,
        Integer slotDurationMinutes,
        String availableDays
    ) {}

    public record BlockSlotRequest(
        @NotNull(message = "hospitalId obligatoire")
        Long hospitalId,
        String department,
        @NotNull(message = "blockedDate obligatoire")
        LocalDate blockedDate,
        String timeSlot,
        String reason
    ) {}

    public record BlockedSlotResponse(
        Long id,
        Long hospitalId,
        String department,
        LocalDate blockedDate,
        String timeSlot,
        String reason,
        Instant createdAt
    ) {}
}
