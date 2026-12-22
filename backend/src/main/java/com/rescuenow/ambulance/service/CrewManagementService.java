package com.rescuenow.ambulance.service;

import com.rescuenow.ambulance.dto.*;
import com.rescuenow.ambulance.entity.*;
import com.rescuenow.ambulance.model.CrewRole;
import com.rescuenow.ambulance.repository.*;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.*;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class CrewManagementService {

    private final CrewMemberRepository crewMemberRepository;
    private final AmbulanceRepository ambulanceRepository;

    public List<CrewMemberDTO> getAllCrewMembers() {
        return crewMemberRepository.findByActiveTrue().stream()
                .map(this::mapToDTO)
                .collect(Collectors.toList());
    }

    public List<CrewMemberDTO> getUnassignedMembers() {
        return crewMemberRepository.findByAssignedAmbulanceIsNullAndActiveTrue().stream()
                .map(this::mapToDTO)
                .collect(Collectors.toList());
    }

    public CrewMemberDTO getCrewMemberById(String id) {
        CrewMember member = crewMemberRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Membre d'équipe non trouvé avec l'id: " + id));
        return mapToDTO(member);
    }

    @Transactional
    public CrewMemberDTO createCrewMember(CrewMemberDTO dto) {
        CrewMember member = CrewMember.builder()
                .firstName(dto.getFirstName())
                .lastName(dto.getLastName())
                .role(dto.getRole())
                .phone(dto.getPhone())
                .email(dto.getEmail())
                .qualification(dto.getQualification())
                .active(true)
                .build();

        if (dto.getAssignedAmbulanceId() != null) {
            Ambulance ambulance = ambulanceRepository.findById(dto.getAssignedAmbulanceId()).orElse(null);
            member.setAssignedAmbulance(ambulance);
        }

        return mapToDTO(crewMemberRepository.save(member));
    }

    @Transactional
    public CrewMemberDTO updateCrewMember(String id, CrewMemberDTO dto) {
        CrewMember member = crewMemberRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Membre d'équipe non trouvé"));

        member.setFirstName(dto.getFirstName());
        member.setLastName(dto.getLastName());
        member.setRole(dto.getRole());
        member.setPhone(dto.getPhone());
        member.setEmail(dto.getEmail());
        member.setQualification(dto.getQualification());

        if (dto.getAssignedAmbulanceId() != null) {
            Ambulance ambulance = ambulanceRepository.findById(dto.getAssignedAmbulanceId()).orElse(null);
            member.setAssignedAmbulance(ambulance);
        } else {
            member.setAssignedAmbulance(null);
        }

        return mapToDTO(crewMemberRepository.save(member));
    }

    @Transactional
    public void deleteCrewMember(String id) {
        CrewMember member = crewMemberRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Membre non trouvé"));
        member.setActive(false);
        member.setAssignedAmbulance(null);
        crewMemberRepository.save(member);
    }

    public AmbulanceCrewSummaryDTO getAmbulanceCrew(String ambulanceId) {
        Ambulance ambulance = ambulanceRepository.findById(ambulanceId)
                .orElseThrow(() -> new RuntimeException("Ambulance non trouvée"));

        List<CrewMember> members = crewMemberRepository.findByAssignedAmbulanceIdAndActiveTrue(ambulanceId);
        List<CrewMemberDTO> memberDTOs = members.stream().map(this::mapToDTO).collect(Collectors.toList());

        String composition = members.stream()
                .map(m -> m.getRole().getLabel())
                .distinct()
                .collect(Collectors.joining(" + "));

        return AmbulanceCrewSummaryDTO.builder()
                .ambulanceId(ambulance.getId())
                .ambulanceRegistration(ambulance.getRegistration())
                .ambulanceLabel(ambulance.getLabel())
                .hasAssignedTeam(!members.isEmpty())
                .teamCount(members.size())
                .compositionSummary(composition.isEmpty() ? "Aucune équipe assignée" : composition)
                .members(memberDTOs)
                .build();
    }

    @Transactional
    public AmbulanceCrewSummaryDTO assignCrewToAmbulance(String ambulanceId, List<String> memberIds) {
        Ambulance ambulance = ambulanceRepository.findById(ambulanceId)
                .orElseThrow(() -> new RuntimeException("Ambulance non trouvée"));

        // Remove old assignments for this ambulance
        List<CrewMember> currentMembers = crewMemberRepository.findByAssignedAmbulanceIdAndActiveTrue(ambulanceId);
        for (CrewMember cm : currentMembers) {
            cm.setAssignedAmbulance(null);
            crewMemberRepository.save(cm);
        }

        // Assign new members
        if (memberIds != null && !memberIds.isEmpty()) {
            List<CrewMember> newMembers = crewMemberRepository.findAllById(memberIds);
            for (CrewMember cm : newMembers) {
                cm.setAssignedAmbulance(ambulance);
                crewMemberRepository.save(cm);
            }
        }

        return getAmbulanceCrew(ambulanceId);
    }

    @Transactional
    public void removeMemberFromAmbulance(String ambulanceId, String memberId) {
        CrewMember member = crewMemberRepository.findById(memberId)
                .orElseThrow(() -> new RuntimeException("Membre non trouvé"));
        if (member.getAssignedAmbulance() != null && member.getAssignedAmbulance().getId().equals(ambulanceId)) {
            member.setAssignedAmbulance(null);
            crewMemberRepository.save(member);
        }
    }

    private CrewMemberDTO mapToDTO(CrewMember member) {
        return CrewMemberDTO.builder()
                .id(member.getId())
                .firstName(member.getFirstName())
                .lastName(member.getLastName())
                .role(member.getRole())
                .roleLabel(member.getRole() != null ? member.getRole().getLabel() : "")
                .phone(member.getPhone())
                .email(member.getEmail())
                .qualification(member.getQualification())
                .active(member.isActive())
                .assignedAmbulanceId(member.getAssignedAmbulance() != null ? member.getAssignedAmbulance().getId() : null)
                .assignedAmbulanceRegistration(member.getAssignedAmbulance() != null ? member.getAssignedAmbulance().getRegistration() : null)
                .build();
    }
}
