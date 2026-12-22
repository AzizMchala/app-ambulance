package com.rescuenow.ambulance.service;

import com.rescuenow.ambulance.dto.InterventionReportDTO;
import com.rescuenow.ambulance.entity.Ambulance;
import com.rescuenow.ambulance.entity.InterventionReport;
import com.rescuenow.ambulance.model.ReportStatus;
import com.rescuenow.ambulance.repository.AmbulanceRepository;
import com.rescuenow.ambulance.repository.InterventionReportRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class InterventionReportService {

    private final InterventionReportRepository reportRepository;
    private final AmbulanceRepository ambulanceRepository;

    public List<InterventionReportDTO> getAllReports() {
        return reportRepository.findAllByOrderByCreatedAtDesc().stream()
                .map(this::mapToDTO)
                .collect(Collectors.toList());
    }

    public List<InterventionReportDTO> getReportsByStatus(ReportStatus status) {
        return reportRepository.findByStatus(status).stream()
                .map(this::mapToDTO)
                .collect(Collectors.toList());
    }

    public InterventionReportDTO getReportById(String id) {
        InterventionReport report = reportRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Rapport d'intervention non trouvé avec l'ID: " + id));
        return mapToDTO(report);
    }

    public InterventionReportDTO getReportByInterventionId(String interventionId) {
        return reportRepository.findByInterventionId(interventionId)
                .map(this::mapToDTO)
                .orElse(null);
    }

    @Transactional
    public InterventionReportDTO createReport(InterventionReportDTO dto) {
        if (dto.getId() != null && !dto.getId().trim().isEmpty() && reportRepository.existsById(dto.getId())) {
            return updateReport(dto.getId(), dto);
        }

        String ambId = (dto.getAmbulanceId() != null && !dto.getAmbulanceId().trim().isEmpty())
                ? dto.getAmbulanceId()
                : "amb-101";

        Ambulance ambulance = ambulanceRepository.findById(ambId)
                .orElseGet(() -> ambulanceRepository.save(
                        Ambulance.builder()
                                .id(ambId)
                                .registration(dto.getAmbulanceRegistration() != null ? dto.getAmbulanceRegistration() : "AMB-101-FR")
                                .label("Ambulance U-01")
                                .vehicleType("REANIMATION")
                                .status("AVAILABLE")
                                .archived(false)
                                .createdAt(LocalDateTime.now())
                                .updatedAt(LocalDateTime.now())
                                .build()
                ));

        InterventionReport report = InterventionReport.builder()
                .id(dto.getId() != null && !dto.getId().trim().isEmpty() ? dto.getId() : "rep-" + System.currentTimeMillis())
                .interventionId(dto.getInterventionId() != null && !dto.getInterventionId().trim().isEmpty() ? dto.getInterventionId() : "INT-" + System.currentTimeMillis())
                .sosId(dto.getSosId())
                .ambulance(ambulance)
                .ambulanceRegistration(ambulance.getRegistration())
                .crewMembersSummary(dto.getCrewMembersSummary())
                .status(dto.getStatus() != null ? dto.getStatus() : ReportStatus.DRAFT)
                .interventionDate(dto.getInterventionDate() != null ? dto.getInterventionDate() : LocalDateTime.now())
                .patientName(dto.getPatientName())
                .patientAge(dto.getPatientAge())
                .patientGender(dto.getPatientGender())
                .medicalHistory(dto.getMedicalHistory())
                .victimStatus(dto.getVictimStatus())
                .consciousnessState(dto.getConsciousnessState())
                .pupilsState(dto.getPupilsState())
                .painScoreEVA(dto.getPainScoreEVA())
                .airwayStatus(dto.getAirwayStatus())
                .deathConfirmedByDoctor(dto.getDeathConfirmedByDoctor())
                .deathConfirmationTime(dto.getDeathConfirmationTime())
                .policeNotified(dto.getPoliceNotified())
                .medicoLegalObstacle(dto.getMedicoLegalObstacle())
                .bodyDestination(dto.getBodyDestination())
                .incidentType(dto.getIncidentType())
                .emergencyLevel(dto.getEmergencyLevel())
                .bloodPressure(dto.getBloodPressure())
                .heartRate(dto.getHeartRate())
                .oxygenSaturation(dto.getOxygenSaturation())
                .glasgowScore(dto.getGlasgowScore())
                .bloodGlucose(dto.getBloodGlucose())
                .temperature(dto.getTemperature())
                .departureTime(dto.getDepartureTime())
                .arrivalPatientTime(dto.getArrivalPatientTime())
                .patientPickupTime(dto.getPatientPickupTime())
                .hospitalArrivalTime(dto.getHospitalArrivalTime())
                .completionTime(dto.getCompletionTime())
                .briefDescription(dto.getBriefDescription())
                .observations(dto.getObservations())
                .actionsPerformed(dto.getActionsPerformed())
                .medicationsAdministered(dto.getMedicationsAdministered())
                .destinationHospital(dto.getDestinationHospital())
                .receivingUnit(dto.getReceivingUnit())
                .patientCondition(dto.getPatientCondition())
                .outcome(dto.getOutcome())
                .additionalComments(dto.getAdditionalComments())
                .createdAt(LocalDateTime.now())
                .updatedAt(LocalDateTime.now())
                .build();

        InterventionReport saved = reportRepository.save(report);
        return mapToDTO(saved);
    }

    @Transactional
    public InterventionReportDTO updateReport(String id, InterventionReportDTO dto) {
        InterventionReport report = reportRepository.findById(id)
                .orElseGet(() -> {
                    String ambId = (dto.getAmbulanceId() != null && !dto.getAmbulanceId().trim().isEmpty())
                            ? dto.getAmbulanceId()
                            : "amb-101";

                    Ambulance ambulance = ambulanceRepository.findById(ambId)
                            .orElseGet(() -> ambulanceRepository.save(
                                    Ambulance.builder()
                                            .id(ambId)
                                            .registration("AMB-101-FR")
                                            .label("Ambulance U-01")
                                            .vehicleType("REANIMATION")
                                            .status("AVAILABLE")
                                            .archived(false)
                                            .createdAt(LocalDateTime.now())
                                            .updatedAt(LocalDateTime.now())
                                            .build()
                            ));

                    return reportRepository.save(
                            InterventionReport.builder()
                                    .id(id)
                                    .interventionId(dto.getInterventionId() != null ? dto.getInterventionId() : "INT-" + System.currentTimeMillis())
                                    .ambulance(ambulance)
                                    .ambulanceRegistration(ambulance.getRegistration())
                                    .status(ReportStatus.DRAFT)
                                    .interventionDate(LocalDateTime.now())
                                    .createdAt(LocalDateTime.now())
                                    .updatedAt(LocalDateTime.now())
                                    .build()
                    );
                });

        if (report.getStatus() == ReportStatus.SUBMITTED && dto.getStatus() != ReportStatus.DRAFT) {
            // Allow idempotency
        }

        if (dto.getAmbulanceId() != null) {
            String ambId = dto.getAmbulanceId();
            Ambulance ambulance = ambulanceRepository.findById(ambId)
                    .orElseGet(() -> ambulanceRepository.save(
                            Ambulance.builder()
                                    .id(ambId)
                                    .registration("AMB-101-FR")
                                    .label("Ambulance U-01")
                                    .vehicleType("REANIMATION")
                                    .status("AVAILABLE")
                                    .archived(false)
                                    .createdAt(LocalDateTime.now())
                                    .updatedAt(LocalDateTime.now())
                                    .build()
                    ));
            report.setAmbulance(ambulance);
            report.setAmbulanceRegistration(ambulance.getRegistration());
        }

        report.setCrewMembersSummary(dto.getCrewMembersSummary());
        if (dto.getStatus() != null) report.setStatus(dto.getStatus());
        if (dto.getInterventionDate() != null) report.setInterventionDate(dto.getInterventionDate());
        if (dto.getPatientName() != null) report.setPatientName(dto.getPatientName());
        if (dto.getPatientAge() != null) report.setPatientAge(dto.getPatientAge());
        if (dto.getPatientGender() != null) report.setPatientGender(dto.getPatientGender());
        if (dto.getMedicalHistory() != null) report.setMedicalHistory(dto.getMedicalHistory());
        if (dto.getVictimStatus() != null) report.setVictimStatus(dto.getVictimStatus());
        if (dto.getConsciousnessState() != null) report.setConsciousnessState(dto.getConsciousnessState());
        if (dto.getPupilsState() != null) report.setPupilsState(dto.getPupilsState());
        if (dto.getPainScoreEVA() != null) report.setPainScoreEVA(dto.getPainScoreEVA());
        if (dto.getAirwayStatus() != null) report.setAirwayStatus(dto.getAirwayStatus());
        if (dto.getDeathConfirmedByDoctor() != null) report.setDeathConfirmedByDoctor(dto.getDeathConfirmedByDoctor());
        if (dto.getDeathConfirmationTime() != null) report.setDeathConfirmationTime(dto.getDeathConfirmationTime());
        if (dto.getPoliceNotified() != null) report.setPoliceNotified(dto.getPoliceNotified());
        if (dto.getMedicoLegalObstacle() != null) report.setMedicoLegalObstacle(dto.getMedicoLegalObstacle());
        if (dto.getBodyDestination() != null) report.setBodyDestination(dto.getBodyDestination());
        if (dto.getIncidentType() != null) report.setIncidentType(dto.getIncidentType());
        if (dto.getEmergencyLevel() != null) report.setEmergencyLevel(dto.getEmergencyLevel());
        if (dto.getBloodPressure() != null) report.setBloodPressure(dto.getBloodPressure());
        if (dto.getHeartRate() != null) report.setHeartRate(dto.getHeartRate());
        if (dto.getOxygenSaturation() != null) report.setOxygenSaturation(dto.getOxygenSaturation());
        if (dto.getGlasgowScore() != null) report.setGlasgowScore(dto.getGlasgowScore());
        if (dto.getBloodGlucose() != null) report.setBloodGlucose(dto.getBloodGlucose());
        if (dto.getTemperature() != null) report.setTemperature(dto.getTemperature());
        
        report.setDepartureTime(dto.getDepartureTime());
        report.setArrivalPatientTime(dto.getArrivalPatientTime());
        report.setPatientPickupTime(dto.getPatientPickupTime());
        report.setHospitalArrivalTime(dto.getHospitalArrivalTime());
        report.setCompletionTime(dto.getCompletionTime());
        report.setBriefDescription(dto.getBriefDescription());
        report.setObservations(dto.getObservations());
        report.setActionsPerformed(dto.getActionsPerformed());
        if (dto.getMedicationsAdministered() != null) report.setMedicationsAdministered(dto.getMedicationsAdministered());
        if (dto.getDestinationHospital() != null) report.setDestinationHospital(dto.getDestinationHospital());
        if (dto.getReceivingUnit() != null) report.setReceivingUnit(dto.getReceivingUnit());
        report.setPatientCondition(dto.getPatientCondition());
        report.setOutcome(dto.getOutcome());
        report.setAdditionalComments(dto.getAdditionalComments());
        report.setUpdatedAt(LocalDateTime.now());

        return mapToDTO(reportRepository.save(report));
    }

    @Transactional
    public InterventionReportDTO submitReport(String id) {
        InterventionReport report = reportRepository.findById(id)
                .orElseGet(() -> {
                    String ambId = "amb-101";
                    Ambulance ambulance = ambulanceRepository.findById(ambId)
                            .orElseGet(() -> ambulanceRepository.save(
                                    Ambulance.builder()
                                            .id(ambId)
                                            .registration("AMB-101-FR")
                                            .label("Ambulance U-01")
                                            .vehicleType("REANIMATION")
                                            .status("AVAILABLE")
                                            .archived(false)
                                            .createdAt(LocalDateTime.now())
                                            .updatedAt(LocalDateTime.now())
                                            .build()
                            ));

                    return reportRepository.save(
                            InterventionReport.builder()
                                    .id(id)
                                    .interventionId("INT-" + System.currentTimeMillis())
                                    .ambulance(ambulance)
                                    .ambulanceRegistration("AMB-101-FR")
                                    .status(ReportStatus.SUBMITTED)
                                    .interventionDate(LocalDateTime.now())
                                    .createdAt(LocalDateTime.now())
                                    .updatedAt(LocalDateTime.now())
                                    .build()
                    );
                });

        report.setStatus(ReportStatus.SUBMITTED);
        report.setUpdatedAt(LocalDateTime.now());
        return mapToDTO(reportRepository.save(report));
    }

    private InterventionReportDTO mapToDTO(InterventionReport report) {
        return InterventionReportDTO.builder()
                .id(report.getId())
                .interventionId(report.getInterventionId())
                .sosId(report.getSosId())
                .ambulanceId(report.getAmbulance() != null ? report.getAmbulance().getId() : null)
                .ambulanceRegistration(report.getAmbulanceRegistration())
                .crewMembersSummary(report.getCrewMembersSummary())
                .status(report.getStatus())
                .statusLabel(report.getStatus() != null ? report.getStatus().getLabel() : "")
                .interventionDate(report.getInterventionDate())
                .patientName(report.getPatientName())
                .patientAge(report.getPatientAge())
                .patientGender(report.getPatientGender())
                .medicalHistory(report.getMedicalHistory())
                .victimStatus(report.getVictimStatus())
                .consciousnessState(report.getConsciousnessState())
                .pupilsState(report.getPupilsState())
                .painScoreEVA(report.getPainScoreEVA())
                .airwayStatus(report.getAirwayStatus())
                .deathConfirmedByDoctor(report.getDeathConfirmedByDoctor())
                .deathConfirmationTime(report.getDeathConfirmationTime())
                .policeNotified(report.getPoliceNotified())
                .medicoLegalObstacle(report.getMedicoLegalObstacle())
                .bodyDestination(report.getBodyDestination())
                .incidentType(report.getIncidentType())
                .emergencyLevel(report.getEmergencyLevel())
                .bloodPressure(report.getBloodPressure())
                .heartRate(report.getHeartRate())
                .oxygenSaturation(report.getOxygenSaturation())
                .glasgowScore(report.getGlasgowScore())
                .bloodGlucose(report.getBloodGlucose())
                .temperature(report.getTemperature())
                .departureTime(report.getDepartureTime())
                .arrivalPatientTime(report.getArrivalPatientTime())
                .patientPickupTime(report.getPatientPickupTime())
                .hospitalArrivalTime(report.getHospitalArrivalTime())
                .completionTime(report.getCompletionTime())
                .briefDescription(report.getBriefDescription())
                .observations(report.getObservations())
                .actionsPerformed(report.getActionsPerformed())
                .medicationsAdministered(report.getMedicationsAdministered())
                .destinationHospital(report.getDestinationHospital())
                .receivingUnit(report.getReceivingUnit())
                .patientCondition(report.getPatientCondition())
                .outcome(report.getOutcome())
                .additionalComments(report.getAdditionalComments())
                .createdAt(report.getCreatedAt())
                .updatedAt(report.getUpdatedAt())
                .build();
    }
}
