package com.rescuenow.ambulance.dto;

import com.rescuenow.ambulance.model.ReportStatus;
import lombok.*;
import java.time.LocalDateTime;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class InterventionReportDTO {
    private String id;
    private String interventionId;
    private String sosId;
    private String ambulanceId;
    private String ambulanceRegistration;
    private String crewMembersSummary;
    private ReportStatus status;
    private String statusLabel;
    private LocalDateTime interventionDate;

    // Patient Identification & Medical History
    private String patientName;
    private Integer patientAge;
    private String patientGender;
    private String medicalHistory;

    // Victim Clinical State & Medico-Legal Status
    private String victimStatus;
    private String consciousnessState;
    private String pupilsState;
    private Integer painScoreEVA;
    private String airwayStatus;

    // Medico-Legal / Death Confirmation Fields
    private String deathConfirmedByDoctor;
    private LocalDateTime deathConfirmationTime;
    private Boolean policeNotified;
    private Boolean medicoLegalObstacle;
    private String bodyDestination;

    // Incident & Triage Classification
    private String incidentType;
    private String emergencyLevel;

    // Vital Signs (Constantes Vitales)
    private String bloodPressure;
    private Integer heartRate;
    private Integer oxygenSaturation;
    private Integer glasgowScore;
    private Double bloodGlucose;
    private Double temperature;

    // Timestamps
    private LocalDateTime departureTime;
    private LocalDateTime arrivalPatientTime;
    private LocalDateTime patientPickupTime;
    private LocalDateTime hospitalArrivalTime;
    private LocalDateTime completionTime;

    // Medical & Care Details
    private String briefDescription;
    private String observations;
    private String actionsPerformed;
    private String medicationsAdministered;
    private String destinationHospital;
    private String receivingUnit;
    private String patientCondition;
    private String outcome;
    private String additionalComments;

    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
