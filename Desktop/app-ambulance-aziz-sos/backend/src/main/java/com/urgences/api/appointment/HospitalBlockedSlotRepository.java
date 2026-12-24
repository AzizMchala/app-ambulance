package com.urgences.api.appointment;

import java.time.LocalDate;
import java.util.List;

import org.springframework.data.jpa.repository.JpaRepository;

import com.urgences.api.appointment.domain.HospitalBlockedSlot;

public interface HospitalBlockedSlotRepository extends JpaRepository<HospitalBlockedSlot, Long> {

    List<HospitalBlockedSlot> findByHospitalIdAndBlockedDate(Long hospitalId, LocalDate blockedDate);

    List<HospitalBlockedSlot> findByHospitalId(Long hospitalId);
}
