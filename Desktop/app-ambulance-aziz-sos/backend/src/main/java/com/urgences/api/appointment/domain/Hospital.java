package com.urgences.api.appointment.domain;

import java.time.Instant;
import java.util.Arrays;
import java.util.List;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "hospitals")
public class Hospital {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(nullable = false, length = 150)
    private String name;

    @Column(nullable = false, length = 255)
    private String address;

    @Column(nullable = false, length = 100)
    private String city;

    @Column(nullable = false, length = 30)
    private String phone;

    @Column(nullable = false, length = 100)
    private String department;

    @Column(name = "available_days", nullable = false, length = 50)
    private String availableDays = "1,2,3,4,5";

    @Column(name = "working_hours_start", nullable = false, length = 10)
    private String workingHoursStart = "08:00";

    @Column(name = "working_hours_end", nullable = false, length = 10)
    private String workingHoursEnd = "17:00";

    @Column(name = "slot_duration_minutes", nullable = false)
    private int slotDurationMinutes = 30;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt = Instant.now();

    protected Hospital() {
    }

    public Hospital(String name, String address, String city, String phone, String department, String availableDays) {
        this.name = name;
        this.address = address;
        this.city = city;
        this.phone = phone;
        this.department = department;
        if (availableDays != null && !availableDays.isBlank()) {
            this.availableDays = availableDays;
        }
    }

    public void updateSchedule(String start, String end, int durationMinutes, String days) {
        if (start != null && !start.isBlank()) this.workingHoursStart = start;
        if (end != null && !end.isBlank()) this.workingHoursEnd = end;
        if (durationMinutes > 0) this.slotDurationMinutes = durationMinutes;
        if (days != null && !days.isBlank()) this.availableDays = days;
    }

    public Long getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getAddress() {
        return address;
    }

    public String getCity() {
        return city;
    }

    public String getPhone() {
        return phone;
    }

    public String getDepartment() {
        return department;
    }

    public String getAvailableDays() {
        return availableDays;
    }

    public String getWorkingHoursStart() {
        return workingHoursStart;
    }

    public String getWorkingHoursEnd() {
        return workingHoursEnd;
    }

    public int getSlotDurationMinutes() {
        return slotDurationMinutes;
    }

    public List<Integer> getParsedAvailableDays() {
        if (availableDays == null || availableDays.isBlank()) {
            return List.of(1, 2, 3, 4, 5);
        }
        return Arrays.stream(availableDays.split(","))
                .map(String::trim)
                .filter(s -> !s.isEmpty())
                .map(Integer::parseInt)
                .toList();
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
