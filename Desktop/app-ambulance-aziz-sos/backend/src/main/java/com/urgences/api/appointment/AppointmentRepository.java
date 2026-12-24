package com.urgences.api.appointment;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;

import com.urgences.api.appointment.domain.Appointment;
import com.urgences.api.appointment.domain.AppointmentStatus;

public interface AppointmentRepository extends JpaRepository<Appointment, Long>, JpaSpecificationExecutor<Appointment> {

    Page<Appointment> findByPatientId(Long patientId, Pageable pageable);

    Optional<Appointment> findByIdAndPatientId(Long id, Long patientId);

    Optional<Appointment> findByQrToken(String qrToken);

    List<Appointment> findByHospitalIdAndAppointmentDateAndStatusNotIn(
        Long hospitalId, LocalDate appointmentDate, List<AppointmentStatus> terminalStatuses
    );

    List<Appointment> findByHospitalIdAndDepartmentAndAppointmentDateAndStatusNotIn(
        Long hospitalId, String department, LocalDate appointmentDate, List<AppointmentStatus> terminalStatuses
    );

    boolean existsByHospitalIdAndAppointmentDateAndTimeSlotAndStatusNotIn(
        Long hospitalId, LocalDate appointmentDate, String timeSlot, List<AppointmentStatus> terminalStatuses
    );

    boolean existsByHospitalIdAndDepartmentAndAppointmentDateAndTimeSlotAndStatusNotIn(
        Long hospitalId, String department, LocalDate appointmentDate, String timeSlot, List<AppointmentStatus> terminalStatuses
    );

    List<Appointment> findByCreatedAtBetween(Instant start, Instant end);

    List<Appointment> findByHospitalIdAndCreatedAtBetween(Long hospitalId, Instant start, Instant end);
}
