package com.urgences.api.fleet;

import java.time.Instant;
import java.util.Map;
import com.urgences.api.common.CurrentUser;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/fleet")
public class FleetController {
    private final FleetService fleet;

    public FleetController(FleetService fleet) { this.fleet = fleet; }

    public record Member(String name, String specialty) {}

    public record Command(Long id, Long version, Long ambulanceId, Long userId, Long sosId,
                          String registration, String label, String vehicleType, String status, String governorate, String bodyStyle,
                          String professionalId, String qualification, Boolean approved, String reason,
                          String name, Integer quantity, Boolean operational, Instant checkedAt,
                          Instant startAt, Instant endAt, String note, Long teamId, java.util.List<Member> members) {}

    public record LogEntry(long id, long version, String kind, Integer odometer, Integer fuelLevel,
                           java.math.BigDecimal litres, java.math.BigDecimal amount,
                           java.time.LocalDate dueDate, Integer dueKm, String referenceNo, Long undoId) {}

    @PostMapping("/logbook")
    public Map<String,Long> recordEntry(@AuthenticationPrincipal Jwt jwt, @RequestBody LogEntry entry) {
        return Map.of("id",fleet.recordEntry(CurrentUser.id(jwt),entry));
    }

    @GetMapping("/history/{key}")
    public Map<String,Object> history(@AuthenticationPrincipal Jwt jwt,@PathVariable String key) {
        return fleet.history(CurrentUser.id(jwt),key);
    }

    @GetMapping
    public Map<String,Object> read(@AuthenticationPrincipal Jwt jwt) {
        return fleet.snapshot(CurrentUser.id(jwt));
    }

    @PostMapping("/{action}")
    public Map<String,Long> execute(@AuthenticationPrincipal Jwt jwt, @PathVariable String action,
                                    @RequestBody Command command) {
        return Map.of("id", fleet.execute(CurrentUser.id(jwt), action, command));
    }
}
