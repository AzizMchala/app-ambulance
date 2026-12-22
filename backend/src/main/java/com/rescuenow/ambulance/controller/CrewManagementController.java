package com.rescuenow.ambulance.controller;

import com.rescuenow.ambulance.dto.*;
import com.rescuenow.ambulance.service.CrewManagementService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping
@RequiredArgsConstructor
@CrossOrigin(origins = "*")
public class CrewManagementController {

    private final CrewManagementService crewManagementService;

    @GetMapping("/crew-members")
    public ResponseEntity<List<CrewMemberDTO>> getAllCrewMembers() {
        return ResponseEntity.ok(crewManagementService.getAllCrewMembers());
    }

    @GetMapping("/crew-members/unassigned")
    public ResponseEntity<List<CrewMemberDTO>> getUnassignedMembers() {
        return ResponseEntity.ok(crewManagementService.getUnassignedMembers());
    }

    @GetMapping("/crew-members/{id}")
    public ResponseEntity<CrewMemberDTO> getCrewMemberById(@PathVariable String id) {
        return ResponseEntity.ok(crewManagementService.getCrewMemberById(id));
    }

    @PostMapping("/crew-members")
    public ResponseEntity<CrewMemberDTO> createCrewMember(@RequestBody CrewMemberDTO dto) {
        return ResponseEntity.status(HttpStatus.CREATED).body(crewManagementService.createCrewMember(dto));
    }

    @PutMapping("/crew-members/{id}")
    public ResponseEntity<CrewMemberDTO> updateCrewMember(@PathVariable String id, @RequestBody CrewMemberDTO dto) {
        return ResponseEntity.ok(crewManagementService.updateCrewMember(id, dto));
    }

    @DeleteMapping("/crew-members/{id}")
    public ResponseEntity<Void> deleteCrewMember(@PathVariable String id) {
        crewManagementService.deleteCrewMember(id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/ambulances/{ambulanceId}/crew")
    public ResponseEntity<AmbulanceCrewSummaryDTO> getAmbulanceCrew(@PathVariable String ambulanceId) {
        return ResponseEntity.ok(crewManagementService.getAmbulanceCrew(ambulanceId));
    }

    @PostMapping("/ambulances/{ambulanceId}/crew")
    public ResponseEntity<AmbulanceCrewSummaryDTO> assignCrewToAmbulance(
            @PathVariable String ambulanceId,
            @RequestBody AssignCrewRequest request) {
        return ResponseEntity.ok(crewManagementService.assignCrewToAmbulance(ambulanceId, request.getMemberIds()));
    }

    @DeleteMapping("/ambulances/{ambulanceId}/crew/{memberId}")
    public ResponseEntity<Void> removeMemberFromAmbulance(
            @PathVariable String ambulanceId,
            @PathVariable String memberId) {
        crewManagementService.removeMemberFromAmbulance(ambulanceId, memberId);
        return ResponseEntity.noContent().build();
    }
}
