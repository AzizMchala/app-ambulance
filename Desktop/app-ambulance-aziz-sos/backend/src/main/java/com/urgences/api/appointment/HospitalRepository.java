package com.urgences.api.appointment;

import org.springframework.data.jpa.repository.JpaRepository;
import com.urgences.api.appointment.domain.Hospital;

public interface HospitalRepository extends JpaRepository<Hospital, Long> {
}
