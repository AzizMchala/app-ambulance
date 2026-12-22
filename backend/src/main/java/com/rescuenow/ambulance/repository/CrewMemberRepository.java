package com.rescuenow.ambulance.repository;

import com.rescuenow.ambulance.entity.CrewMember;
import com.rescuenow.ambulance.model.CrewRole;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface CrewMemberRepository extends JpaRepository<CrewMember, String> {
    List<CrewMember> findByActiveTrue();
    List<CrewMember> findByAssignedAmbulanceIdAndActiveTrue(String ambulanceId);
    List<CrewMember> findByRoleAndActiveTrue(CrewRole role);
    List<CrewMember> findByAssignedAmbulanceIsNullAndActiveTrue();
}
