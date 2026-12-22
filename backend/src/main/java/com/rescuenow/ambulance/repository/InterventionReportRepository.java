package com.rescuenow.ambulance.repository;

import com.rescuenow.ambulance.entity.InterventionReport;
import com.rescuenow.ambulance.model.ReportStatus;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface InterventionReportRepository extends JpaRepository<InterventionReport, String> {
    List<InterventionReport> findByStatus(ReportStatus status);
    List<InterventionReport> findByAmbulanceId(String ambulanceId);
    Optional<InterventionReport> findByInterventionId(String interventionId);
    List<InterventionReport> findAllByOrderByCreatedAtDesc();
}
