package com.rescuenow.ambulance.entity;

import com.rescuenow.ambulance.model.ReportStatus;
import jakarta.persistence.*;
import lombok.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "intervention_reports")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class InterventionReport {

    @Id
    private String id;

    @Column(name = "intervention_id", nullable = false)
    private String interventionId;

    @Column(name = "sos_id")
    private String sosId;

    @ManyToOne(fetch = FetchType.EAGER)
    @JoinColumn(name = "ambulance_id", nullable = true)
    private Ambulance ambulance;

    @Column(name = "ambulance_registration")
    private String ambulanceRegistration;

    @Column(name = "crew_members_summary", columnDefinition = "TEXT")
    private String crewMembersSummary;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private ReportStatus status;

    @Column(name = "intervention_date", nullable = false)
    private LocalDateTime interventionDate;

    // Patient & Medical History
    @Column(name = "patient_name")
    private String patientName;

    @Column(name = "patient_age")
    private Integer patientAge;

    @Column(name = "patient_gender")
    private String patientGender;

    @Column(name = "medical_history", columnDefinition = "TEXT")
    private String medicalHistory;

    // Victim Clinical State & Medico-Legal
    @Column(name = "victim_status")
    private String victimStatus;

    @Column(name = "consciousness_state")
    private String consciousnessState;

    @Column(name = "pupils_state")
    private String pupilsState;

    @Column(name = "pain_score_eva")
    private Integer painScoreEVA;

    @Column(name = "airway_status")
    private String airwayStatus;

    @Column(name = "death_confirmed_by_doctor")
    private String deathConfirmedByDoctor;

    @Column(name = "death_confirmation_time")
    private LocalDateTime deathConfirmationTime;

    @Column(name = "police_notified")
    private Boolean policeNotified;

    @Column(name = "medico_legal_obstacle")
    private Boolean medicoLegalObstacle;

    @Column(name = "body_destination")
    private String bodyDestination;

    // Incident & Triage
    @Column(name = "incident_type")
    private String incidentType;

    @Column(name = "emergency_level")
    private String emergencyLevel;

    // Vital Signs
    @Column(name = "blood_pressure")
    private String bloodPressure;

    @Column(name = "heart_rate")
    private Integer heartRate;

    @Column(name = "oxygen_saturation")
    private Integer oxygenSaturation;

    @Column(name = "glasgow_score")
    private Integer glasgowScore;

    @Column(name = "blood_glucose")
    private Double bloodGlucose;

    private Double temperature;

    // Timestamps
    @Column(name = "departure_time")
    private LocalDateTime departureTime;

    @Column(name = "arrival_patient_time")
    private LocalDateTime arrivalPatientTime;

    @Column(name = "patient_pickup_time")
    private LocalDateTime patientPickupTime;

    @Column(name = "hospital_arrival_time")
    private LocalDateTime hospitalArrivalTime;

    @Column(name = "completion_time")
    private LocalDateTime completionTime;

    // Medical Details & Care
    @Column(name = "brief_description", columnDefinition = "TEXT")
    private String briefDescription;

    @Column(columnDefinition = "TEXT")
    private String observations;

    @Column(name = "actions_performed", columnDefinition = "TEXT")
    private String actionsPerformed;

    @Column(name = "medications_administered", columnDefinition = "TEXT")
    private String medicationsAdministered;

    @Column(name = "destination_hospital")
    private String destinationHospital;

    @Column(name = "receiving_unit")
    private String receivingUnit;

    @Column(name = "patient_condition")
    private String patientCondition;

    private String outcome;

    @Column(name = "additional_comments", columnDefinition = "TEXT")
    private String additionalComments;

    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(name = "updated_at", nullable = false)
    private LocalDateTime updatedAt;

    @PrePersist
    public void onCreate() {
        if (id == null || id.trim().isEmpty()) id = "rep-" + System.currentTimeMillis();
        createdAt = LocalDateTime.now();
        updatedAt = LocalDateTime.now();
        if (status == null) status = ReportStatus.DRAFT;
        if (interventionDate == null) interventionDate = LocalDateTime.now();
    }

    @PreUpdate
    public void onUpdate() {
        updatedAt = LocalDateTime.now();
    }
}
