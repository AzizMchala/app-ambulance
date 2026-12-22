package com.rescuenow.ambulance.dto;

import lombok.*;
import java.util.List;

@Data
@NoArgsConstructor
@AllArgsConstructor
public class AssignCrewRequest {
    private List<String> memberIds;
}
