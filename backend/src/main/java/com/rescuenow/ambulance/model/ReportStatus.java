package com.rescuenow.ambulance.model;

public enum ReportStatus {
    DRAFT("Brouillon"),
    SUBMITTED("Soumis");

    private final String label;

    ReportStatus(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }
}
