package com.rescuenow.ambulance.repository;

import com.rescuenow.ambulance.entity.Ambulance;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface AmbulanceRepository extends JpaRepository<Ambulance, String> {
    List<Ambulance> findByArchivedFalse();
    Optional<Ambulance> findByRegistration(String registration);
}
