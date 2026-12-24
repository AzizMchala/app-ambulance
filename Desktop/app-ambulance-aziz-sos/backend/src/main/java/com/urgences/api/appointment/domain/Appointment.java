package com.urgences.api.appointment.domain;

import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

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
@Table(name = "appointments")
public class Appointment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "patient_id", nullable = false, updatable = false)
    private User patient;

    @Column(name = "hospital_id", nullable = false)
    private Long hospitalId;

    @Column(name = "hospital_name", nullable = false, length = 150)
    private String hospitalName;

    @Column(nullable = false, length = 100)
    private String department;

    @Column(name = "appointment_date", nullable = false)
    private LocalDate appointmentDate;

    @Column(name = "time_slot", nullable = false, length = 30)
    private String timeSlot;

    @Column(nullable = false, length = 500)
    private String reason;

    @Column(name = "additional_info", columnDefinition = "TEXT")
    private String additionalInfo;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private AppointmentStatus status = AppointmentStatus.PENDING;

    @Column(name = "decision_message", length = 500)
    private String decisionMessage;

    @Column(name = "qr_token", length = 64, unique = true)
    private String qrToken;

    @Column(name = "qr_token_created_at")
    private Instant qrTokenCreatedAt;

    @Column(name = "checked_in", nullable = false)
    private boolean checkedIn = false;

    @Column(name = "checked_in_at")
    private Instant checkedInAt;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "checked_in_by_user_id")
    private User checkedInByUser;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt = Instant.now();

    @Version
    private Long version;

    protected Appointment() {
    }

    public Appointment(User patient, Long hospitalId, String hospitalName, String department,
            LocalDate appointmentDate, String timeSlot, String reason, String additionalInfo) {
        this.patient = patient;
        this.hospitalId = hospitalId;
        this.hospitalName = hospitalName;
        this.department = department;
        this.appointmentDate = appointmentDate;
        this.timeSlot = timeSlot;
        this.reason = reason;
        this.additionalInfo = additionalInfo;
        this.status = AppointmentStatus.PENDING;
        this.checkedIn = false;
        this.createdAt = Instant.now();
        this.updatedAt = this.createdAt;
    }

    public void generateQrToken() {
        if (this.qrToken == null) {
            this.qrToken = "PASS-" + UUID.randomUUID().toString().replace("-", "").toUpperCase();
            this.qrTokenCreatedAt = Instant.now();
            this.updatedAt = Instant.now();
        }
    }

    public void checkIn(User staffUser) {
        this.checkedIn = true;
        this.checkedInAt = Instant.now();
        this.checkedInByUser = staffUser;
        this.updatedAt = Instant.now();
    }

    public void update(LocalDate date, String slot, String reason, String info) {
        this.appointmentDate = date;
        this.timeSlot = slot;
        this.reason = reason;
        this.additionalInfo = info;
        this.updatedAt = Instant.now();
    }

    public void cancel() {
        this.status = AppointmentStatus.CANCELLED;
        this.updatedAt = Instant.now();
    }

    public void decide(AppointmentStatus newStatus, String message) {
        this.status = newStatus;
        if (message != null && !message.isBlank()) {
            this.decisionMessage = message;
        }
        if (newStatus == AppointmentStatus.CONFIRMED) {
            generateQrToken();
        }
        this.updatedAt = Instant.now();
    }

    public Long getId() {
        return id;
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

    public String getDepartment() {
        return department;
    }

    public LocalDate getAppointmentDate() {
        return appointmentDate;
    }

    public String getTimeSlot() {
        return timeSlot;
    }

    public String getReason() {
        return reason;
    }

    public String getAdditionalInfo() {
        return additionalInfo;
    }

    public AppointmentStatus getStatus() {
        return status;
    }

    public String getDecisionMessage() {
        return decisionMessage;
    }

    public String getQrToken() {
        return qrToken;
    }

    public Instant getQrTokenCreatedAt() {
        return qrTokenCreatedAt;
    }

    public boolean isCheckedIn() {
        return checkedIn;
    }

    public Instant getCheckedInAt() {
        return checkedInAt;
    }

    public User getCheckedInByUser() {
        return checkedInByUser;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }
}
