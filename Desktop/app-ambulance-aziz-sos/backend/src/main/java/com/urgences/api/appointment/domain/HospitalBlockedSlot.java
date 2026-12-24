package com.urgences.api.appointment.domain;

import java.time.Instant;
import java.time.LocalDate;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "hospital_blocked_slots")
public class HospitalBlockedSlot {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "hospital_id", nullable = false)
    private Long hospitalId;

    @Column(length = 100)
    private String department;

    @Column(name = "blocked_date", nullable = false)
    private LocalDate blockedDate;

    @Column(name = "time_slot", length = 30)
    private String timeSlot;

    @Column(length = 255)
    private String reason;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    protected HospitalBlockedSlot() {
    }

    public HospitalBlockedSlot(Long hospitalId, String department, LocalDate blockedDate, String timeSlot, String reason) {
        this.hospitalId = hospitalId;
        this.department = department;
        this.blockedDate = blockedDate;
        this.timeSlot = timeSlot;
        this.reason = reason;
        this.createdAt = Instant.now();
    }

    public Long getId() {
        return id;
    }

    public Long getHospitalId() {
        return hospitalId;
    }

    public String getDepartment() {
        return department;
    }

    public LocalDate getBlockedDate() {
        return blockedDate;
    }

    public String getTimeSlot() {
        return timeSlot;
    }

    public String getReason() {
        return reason;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
