package com.urgences.api.fleet;

import java.util.List;
import java.util.Map;

public final class FleetPorts {
    private FleetPorts() {}

    public interface FleetReadPort {
        Map<String,Object> snapshot(long actor);
    }
    public interface FleetReservationPort {
        long reserve(long actor, long ambulanceId, long version, long sosId);
        long advance(long actor, long missionId, long version, String status);
    }
    public interface MissionReadPort {
        List<Map<String,Object>> missions(long actor);
    }
}
