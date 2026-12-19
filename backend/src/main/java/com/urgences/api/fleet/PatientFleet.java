package com.urgences.api.fleet;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Vue en lecture seule avant envoi du SOS. Aucun identifiant, nom de soignant ou trajet. */
@Service
public class PatientFleet {
    public record Detail(String name, int quantity) {}
    public record Ambulance(String label, String governorate, String bodyStyle, String vehicleType,
                            List<Detail> specialties, List<Detail> equipment) {}

    private final JdbcTemplate db;

    public PatientFleet(JdbcTemplate db) {
        this.db = db;
    }

    @Transactional(readOnly = true)
    public List<Ambulance> available() {
        // L'union évite de multiplier les quantités par le nombre de soignants.
        return db.query("""
            WITH ready AS (
                SELECT a.id, a.label, a.governorate, a.body_style, a.vehicle_type, a.team_id, a.hospital_id
                FROM ambulances a
                JOIN hospitals h ON h.id = a.hospital_id AND h.is_active = 1
                JOIN paramedic_profiles p ON p.user_id = a.paramedic_user_id AND p.hospital_id = h.id
                WHERE h.id = 1 AND a.archived = 0 AND a.status = 'AVAILABLE' AND a.maintenance_reason IS NULL
                    AND p.approved = 1 AND p.archived = 0
                    AND NOT EXISTS (SELECT 1 FROM ambulance_missions m WHERE m.ambulance_id = a.id AND m.active_flag = 1)
            )
            SELECT a.id, a.label, a.governorate, a.body_style, a.vehicle_type, d.kind, d.name, d.quantity
            FROM ready a LEFT JOIN (
                SELECT r.id, 'equipment' AS kind, e.name COLLATE utf8mb4_unicode_ci AS name, SUM(e.quantity) AS quantity
                FROM ready r JOIN ambulance_equipment e ON e.ambulance_id = r.id AND e.hospital_id = r.hospital_id
                WHERE e.operational = 1 GROUP BY r.id, e.name
                UNION ALL
                SELECT r.id, 'specialty', m.specialty, COUNT(*)
                FROM ready r JOIN medical_teams t ON t.id = r.team_id AND t.hospital_id = r.hospital_id
                JOIN medical_team_members m ON m.team_id = t.id GROUP BY r.id, m.specialty
            ) d ON d.id = a.id
            ORDER BY a.governorate, a.label, a.id, d.name
            """, rs -> {
                var vehicles = new LinkedHashMap<Long, Ambulance>();
                while (rs.next()) {
                    long id = rs.getLong("id");
                    var vehicle = vehicles.get(id);
                    if (vehicle == null) {
                        vehicle = new Ambulance(rs.getString("label"), rs.getString("governorate"),
                                rs.getString("body_style"), rs.getString("vehicle_type"),
                                new ArrayList<>(), new ArrayList<>());
                        vehicles.put(id, vehicle);
                    }
                    String kind = rs.getString("kind");
                    if (kind == null) continue;
                    var details = kind.equals("equipment") ? vehicle.equipment() : vehicle.specialties();
                    details.add(new Detail(rs.getString("name"), rs.getInt("quantity")));
                }
                return List.copyOf(vehicles.values());
            });
    }
}
