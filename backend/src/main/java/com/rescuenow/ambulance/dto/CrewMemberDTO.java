package com.rescuenow.ambulance.dto;

import com.rescuenow.ambulance.model.CrewRole;
import lombok.*;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CrewMemberDTO {
    private String id;
    private String firstName;
    private String lastName;
    private CrewRole role;
    private String roleLabel;
    private String phone;
    private String email;
    private String qualification;
    private boolean active;
    private String assignedAmbulanceId;
    private String assignedAmbulanceRegistration;
}
