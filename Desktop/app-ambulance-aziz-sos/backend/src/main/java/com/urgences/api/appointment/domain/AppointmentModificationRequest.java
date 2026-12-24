package com.urgences.api.appointment.domain;

import java.time.Instant;
import java.time.LocalDate;

import com.urgences.api.user.User;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.Version;

@Entity
@Table(name = "appointment_modification_requests")
public class AppointmentModificationRequest {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "appointment_id", nullable = false, updatable = false)
    private Appointment appointment;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "patient_id", nullable = false, updatable = false)
    private User patient;

    @Column(name = "hospital_id", nullable = false, updatable = false)
    private Long hospitalId;

    @Column(name = "hospital_name", nullable = false, updatable = false, length = 150)
    private String hospitalName;

    @Column(name = "old_date", nullable = false, updatable = false)
    private LocalDate oldDate;

    @Column(name = "old_time_slot", nullable = false, updatable = false, length = 30)
    private String oldTimeSlot;

    @Column(name = "old_reason", nullable = false, updatable = false, length = 500)
    private String oldReason;

    @Column(name = "new_date", nullable = false, updatable = false)
    private LocalDate newDate;

    @Column(name = "new_time_slot", nullable = false, updatable = false, length = 30)
    private String newTimeSlot;

    @Column(name = "new_reason", nullable = false, updatable = false, length = 500)
    private String newReason;

    @Column(name = "patient_message", length = 500)
    private String patientMessage;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ModificationStatus status = ModificationStatus.PENDING;

    @Column(name = "hospital_response", length = 500)
    private String hospitalResponse;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "reviewed_at")
    private Instant reviewedAt;

    @Version
    private Long version;

    protected AppointmentModificationRequest() {
    }

    public AppointmentModificationRequest(Appointment appointment, User patient, Long hospitalId, String hospitalName,
            LocalDate oldDate, String oldTimeSlot, String oldReason,
            LocalDate newDate, String newTimeSlot, String newReason, String patientMessage) {
        this.appointment = appointment;
        this.patient = patient;
        this.hospitalId = hospitalId;
        this.hospitalName = hospitalName;
        this.oldDate = oldDate;
        this.oldTimeSlot = oldTimeSlot;
        this.oldReason = oldReason;
        this.newDate = newDate;
        this.newTimeSlot = newTimeSlot;
        this.newReason = newReason;
        this.patientMessage = patientMessage;
        this.status = ModificationStatus.PENDING;
        this.createdAt = Instant.now();
    }

    public void approve(String responseMessage) {
        this.status = ModificationStatus.APPROVED;
        this.hospitalResponse = responseMessage;
        this.reviewedAt = Instant.now();
    }

    public void reject(String responseMessage) {
        this.status = ModificationStatus.REJECTED;
        this.hospitalResponse = responseMessage;
        this.reviewedAt = Instant.now();
    }

    public Long getId() {
        return id;
    }

    public Appointment getAppointment() {
        return appointment;
    }

    public User getPatient() {
        return patient;
    }

    public Long getHospitalId() {
        return hospitalId;
    }

    public String getHospitalName() {
        return hospitalName;
    }

    public LocalDate getOldDate() {
        return oldDate;
    }

    public String getOldTimeSlot() {
        return oldTimeSlot;
    }

    public String getOldReason() {
        return oldReason;
    }

    public LocalDate getNewDate() {
        return newDate;
    }

    public String getNewTimeSlot() {
        return newTimeSlot;
    }

    public String getNewReason() {
        return newReason;
    }

    public String getPatientMessage() {
        return patientMessage;
    }

    public ModificationStatus getStatus() {
        return status;
    }

    public String getHospitalResponse() {
        return hospitalResponse;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getReviewedAt() {
        return reviewedAt;
    }
}
