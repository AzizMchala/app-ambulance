package com.rescuenow.ambulance.model;

public enum CrewRole {
    CHAUFFEUR("Chauffeur"),
    AMBULANCIER("Ambulancier"),
    INFIRMIER("Infirmier"),
    MEDECIN("Médecin");

    private final String label;

    CrewRole(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }
}
