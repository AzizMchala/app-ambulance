package com.urgences.api.appointment.domain;

public enum AppointmentStatus {
    PENDING,
    CONFIRMED,
    REJECTED,
    CANCELLED,
    COMPLETED;

    public boolean isEditable() {
        return this == PENDING;
    }

    public boolean isCancellable() {
        return this == PENDING || this == CONFIRMED;
    }
}
