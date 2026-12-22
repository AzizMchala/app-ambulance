package com.rescuenow.ambulance.dto;

import lombok.*;
import java.util.List;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class AmbulanceCrewSummaryDTO {
    private String ambulanceId;
    private String ambulanceRegistration;
    private String ambulanceLabel;
    private boolean hasAssignedTeam;
    private int teamCount;
    private String compositionSummary;
    private List<CrewMemberDTO> members;
}
