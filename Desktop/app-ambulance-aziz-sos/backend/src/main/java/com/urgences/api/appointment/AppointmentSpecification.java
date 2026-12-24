package com.urgences.api.appointment;

import java.time.LocalDate;
import java.util.ArrayList;

import org.springframework.data.jpa.domain.Specification;

import com.urgences.api.appointment.domain.Appointment;
import com.urgences.api.appointment.domain.AppointmentStatus;

import jakarta.persistence.criteria.Predicate;

public abstract class AppointmentSpecification {

    public static Specification<Appointment> patientSearch(
            Long patientId,
            String search,
            Long hospitalId,
            String department,
            AppointmentStatus status,
            LocalDate date,
            LocalDate startDate,
            LocalDate endDate) {

        return (root, query, cb) -> {
            var predicates = new ArrayList<Predicate>();

            // Le patient ne voit QUE ses propres rendez-vous
            predicates.add(cb.equal(root.get("patient").get("id"), patientId));

            if (search != null && !search.isBlank()) {
                String term = "%" + search.trim().toLowerCase() + "%";
                var hospitalMatch = cb.like(cb.lower(root.get("hospitalName")), term);
                var deptMatch = cb.like(cb.lower(root.get("department")), term);
                var reasonMatch = cb.like(cb.lower(root.get("reason")), term);
                predicates.add(cb.or(hospitalMatch, deptMatch, reasonMatch));
            }

            if (hospitalId != null) {
                predicates.add(cb.equal(root.get("hospitalId"), hospitalId));
            }

            if (department != null && !department.isBlank()) {
                predicates.add(cb.like(cb.lower(root.get("department")), "%" + department.trim().toLowerCase() + "%"));
            }

            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }

            if (date != null) {
                predicates.add(cb.equal(root.get("appointmentDate"), date));
            } else {
                if (startDate != null) {
                    predicates.add(cb.greaterThanOrEqualTo(root.get("appointmentDate"), startDate));
                }
                if (endDate != null) {
                    predicates.add(cb.lessThanOrEqualTo(root.get("appointmentDate"), endDate));
                }
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };
    }

    public static Specification<Appointment> hospitalSearch(
            Long hospitalId,
            String patientName,
            String search,
            String department,
            AppointmentStatus status,
            LocalDate date,
            LocalDate startDate,
            LocalDate endDate,
            String timeSlot) {

        return (root, query, cb) -> {
            var predicates = new ArrayList<Predicate>();

            if (hospitalId != null) {
                predicates.add(cb.equal(root.get("hospitalId"), hospitalId));
            }

            String searchStr = patientName != null && !patientName.isBlank() ? patientName : search;
            if (searchStr != null && !searchStr.isBlank()) {
                String term = "%" + searchStr.trim().toLowerCase() + "%";
                var patientNameMatch = cb.like(cb.lower(root.get("patient").get("fullName")), term);
                var patientEmailMatch = cb.like(cb.lower(root.get("patient").get("email")), term);
                var deptMatch = cb.like(cb.lower(root.get("department")), term);
                predicates.add(cb.or(patientNameMatch, patientEmailMatch, deptMatch));
            }

            if (department != null && !department.isBlank()) {
                predicates.add(cb.like(cb.lower(root.get("department")), "%" + department.trim().toLowerCase() + "%"));
            }

            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }

            if (timeSlot != null && !timeSlot.isBlank()) {
                predicates.add(cb.equal(root.get("timeSlot"), timeSlot.trim()));
            }

            if (date != null) {
                predicates.add(cb.equal(root.get("appointmentDate"), date));
            } else {
                if (startDate != null) {
                    predicates.add(cb.greaterThanOrEqualTo(root.get("appointmentDate"), startDate));
                }
                if (endDate != null) {
                    predicates.add(cb.lessThanOrEqualTo(root.get("appointmentDate"), endDate));
                }
            }

            return cb.and(predicates.toArray(new Predicate[0]));
        };
    }
}
