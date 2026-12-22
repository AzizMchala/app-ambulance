package com.rescuenow.ambulance.controller;

import com.rescuenow.ambulance.dto.InterventionReportDTO;
import com.rescuenow.ambulance.model.ReportStatus;
import com.rescuenow.ambulance.service.InterventionReportService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/reports")
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class InterventionReportController {

    private final InterventionReportService reportService;

    @GetMapping
    public ResponseEntity<List<InterventionReportDTO>> getAllReports(@RequestParam(required = false) ReportStatus status) {
        if (status != null) {
            return ResponseEntity.ok(reportService.getReportsByStatus(status));
        }
        return ResponseEntity.ok(reportService.getAllReports());
    }

    @GetMapping("/{id}")
    public ResponseEntity<InterventionReportDTO> getReportById(@PathVariable String id) {
        return ResponseEntity.ok(reportService.getReportById(id));
    }

    @GetMapping("/mission/{interventionId}")
    public ResponseEntity<InterventionReportDTO> getReportByInterventionId(@PathVariable String interventionId) {
        InterventionReportDTO dto = reportService.getReportByInterventionId(interventionId);
        if (dto == null) {
            return ResponseEntity.notFound().build();
        }
        return ResponseEntity.ok(dto);
    }

    @PostMapping
    public ResponseEntity<InterventionReportDTO> createReport(@RequestBody InterventionReportDTO dto) {
        return ResponseEntity.status(HttpStatus.CREATED).body(reportService.createReport(dto));
    }

    @PutMapping("/{id}")
    public ResponseEntity<InterventionReportDTO> updateReport(@PathVariable String id, @RequestBody InterventionReportDTO dto) {
        return ResponseEntity.ok(reportService.updateReport(id, dto));
    }

    @PostMapping("/{id}/submit")
    public ResponseEntity<InterventionReportDTO> submitReport(@PathVariable String id) {
        return ResponseEntity.ok(reportService.submitReport(id));
    }
}
