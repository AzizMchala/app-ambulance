package com.urgences.api.appointment;

import java.util.Optional;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import com.urgences.api.appointment.domain.AppointmentModificationRequest;
import com.urgences.api.appointment.domain.ModificationStatus;

public interface AppointmentModificationRepository extends JpaRepository<AppointmentModificationRequest, Long> {

    Page<AppointmentModificationRequest> findByPatientId(Long patientId, Pageable pageable);

    Page<AppointmentModificationRequest> findByHospitalIdAndStatus(Long hospitalId, ModificationStatus status, Pageable pageable);

    Page<AppointmentModificationRequest> findByStatus(ModificationStatus status, Pageable pageable);

    Optional<AppointmentModificationRequest> findByIdAndPatientId(Long id, Long patientId);

    boolean existsByAppointmentIdAndStatus(Long appointmentId, ModificationStatus status);
}
