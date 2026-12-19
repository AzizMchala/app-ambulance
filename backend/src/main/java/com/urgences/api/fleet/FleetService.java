package com.urgences.api.fleet;

import com.urgences.api.common.ApiException;
import com.urgences.api.fleet.FleetController.Command;
import com.urgences.api.sos.ResponderSosService;
import com.urgences.api.sos.domain.SosStatus;
import com.urgences.api.sos.dto.SosDtos.UpdateSosStatusRequest;
import java.time.*;
import java.util.*;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional
public class FleetService implements FleetPorts.FleetReadPort, FleetPorts.FleetReservationPort,
        FleetPorts.MissionReadPort {
    private final JdbcTemplate db;
    private final ResponderSosService sos;
    private static final String BUMP = ",updated_at=UTC_TIMESTAMP(6),version=version+1 WHERE id=?";
    private static final String VEHICLES = " FROM ambulances a WHERE a.hospital_id=1 AND NOT a.archived";
    private static final String VISIBLE = " AND (? OR a.paramedic_user_id=?)";
    // L'hôpital peut démarrer le SOS avant d'attribuer un véhicule.
    private static final String ASSIGNABLE = """
            s.status IN ('ACCEPTED','IN_PROGRESS')
            AND NOT EXISTS (SELECT 1 FROM ambulance_missions m WHERE m.sos_request_id=s.id AND m.active_flag=1)
            """;
    private static final List<String> STEPS = List.of("ASSIGNED","EN_ROUTE","ON_SITE","TRANSPORTING","ARRIVED","COMPLETED");

    public FleetService(JdbcTemplate db, ResponderSosService sos) {
        this.db = db;
        this.sos = sos;
    }

    record Access(long id, boolean admin, boolean dispatcher) {}

    // Les commandes du site partagent ce verrou, y compris les tests d'intervalles vides.
    private Access access(long actor, boolean write) {
        if (write) db.queryForObject("SELECT id FROM hospitals WHERE id=1 AND is_active FOR UPDATE", Long.class);
        var roles = db.queryForList("""
            SELECT u.role, IF(f.user_id IS NULL,0,1) AS manages
            FROM users u LEFT JOIN fleet_admins f ON f.user_id=u.id
            JOIN hospitals h ON h.id=1 AND h.is_active
            LEFT JOIN paramedic_profiles p ON p.user_id=u.id AND p.hospital_id=h.id
            WHERE u.id=? AND (u.role='RESPONDER' OR (u.role='PARAMEDIC' AND NOT p.archived))
            """,actor);
        allow(!roles.isEmpty());
        boolean dispatcher = "RESPONDER".equals(roles.getFirst().get("role"));
        return new Access(actor, dispatcher && number(roles.getFirst(),"manages")==1,dispatcher);
    }

    @Transactional(readOnly=true)
    public Map<String,Object> snapshot(long actor) {
        var a = access(actor,false);
        String scope = " IN (SELECT a.id" + VEHICLES + VISIBLE + ")";
        var result = new LinkedHashMap<String,Object>();
        result.put("admin",a.admin());
        result.put("dispatcher",a.dispatcher());
        result.put("vehicles",db.queryForList("SELECT a.id,a.qr_key,plate_number,label,vehicle_type,body_style,"
                + "IF(maintenance_reason IS NULL,status,'MAINTENANCE') AS status,maintenance_reason,paramedic_user_id,team_id,version,governorate"
                + VEHICLES + VISIBLE + " ORDER BY label",a.dispatcher(),actor));
        String teamScope = " WHERE t.hospital_id=1 AND (? OR t.id IN (SELECT a.team_id"+VEHICLES+VISIBLE+"))";
        var teams=db.queryForList("SELECT t.id,t.name,t.version FROM medical_teams t"+teamScope+" ORDER BY t.name",
                a.dispatcher(),a.dispatcher(),actor);
        var members=db.queryForList("SELECT m.team_id,m.name,m.specialty FROM medical_team_members m JOIN medical_teams t ON t.id=m.team_id"
                +teamScope+" ORDER BY m.id",a.dispatcher(),a.dispatcher(),actor);
        for (var team:teams) team.put("members",members.stream().filter(m->number(m,"team_id")==number(team,"id")).toList());
        result.put("teams",teams);
        result.put("profiles",db.queryForList("""
            SELECT p.id,p.user_id,u.full_name,p.professional_id,p.qualification,p.approved+0 AS approved,
                   p.rejection_reason,p.version,IF(u.password_hash='!' AND u.email LIKE '%@fleet.invalid',1,0) AS local_driver FROM paramedic_profiles p JOIN users u ON u.id=p.user_id
            WHERE p.hospital_id=1 AND NOT p.archived AND (? OR p.user_id=?) ORDER BY u.full_name
            """,a.dispatcher(),actor));
        result.put("accounts",a.admin()?db.queryForList("""
            SELECT id,full_name FROM users WHERE role='PARAMEDIC'
            AND id NOT IN (SELECT user_id FROM paramedic_profiles)
            """):List.of());
        result.put("logbook",db.queryForList("""
            SELECT id,ambulance_id,kind,odometer,fuel_level,litres,amount,due_km,reference_no,
                DATE_FORMAT(due_date,'%Y-%m-%d') AS due_date,
                DATE_FORMAT(recorded_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS recorded_at
            FROM vehicle_logbook WHERE ambulance_id
            """+scope+" ORDER BY id DESC",a.dispatcher(),actor));
        result.put("equipment",db.queryForList("""
            SELECT id,ambulance_id,name,quantity,operational+0 AS operational,
            DATE_FORMAT(checked_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS checked_at,version
            FROM ambulance_equipment WHERE hospital_id=1 AND ambulance_id
            """+scope,a.dispatcher(),actor));
        result.put("slots",db.queryForList("""
            SELECT id,ambulance_id,note,version,DATE_FORMAT(start_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS start_at,
            DATE_FORMAT(end_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS end_at
            FROM availability_slots WHERE hospital_id=1 AND ambulance_id
            """+scope+" ORDER BY start_at",a.dispatcher(),actor));
        result.put("missions",readMissions(a));
        result.put("requests",a.dispatcher()?db.queryForList(
                "SELECT s.id,s.address,s.status,DATE_FORMAT(s.created_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS created_at FROM sos_requests s WHERE " + ASSIGNABLE
                + " ORDER BY s.created_at DESC,s.id DESC"):List.of());
        return result;
    }

    public List<Map<String,Object>> missions(long actor) { return readMissions(access(actor,false)); }

    private List<Map<String,Object>> readMissions(Access a) {
        return db.queryForList("""
            SELECT m.id,m.ambulance_id,m.sos_request_id,m.status,m.version,m.active_flag,
            DATE_FORMAT(m.assigned_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS assigned_at,
            DATE_FORMAT(m.completed_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS completed_at,
            a.label AS vehicle_label,a.plate_number,
            IF(m.active_flag=1,s.address,NULL) AS address,
            IF(m.active_flag=1,s.latitude,NULL) AS latitude,IF(m.active_flag=1,s.longitude,NULL) AS longitude
            FROM ambulance_missions m JOIN ambulances a ON a.id=m.ambulance_id
            JOIN sos_requests s ON s.id=m.sos_request_id WHERE a.hospital_id=1
            AND (? OR (a.paramedic_user_id=? AND m.active_flag=1)) ORDER BY m.id DESC
            """,a.dispatcher(),a.id());
    }

    @Transactional(readOnly=true)
    public Map<String,Object> history(long actor,String key) {
        var a=access(actor,false);
        var vehicles=db.queryForList("""
            SELECT a.id,a.label,a.plate_number,a.body_style,a.governorate,a.vehicle_type,a.status,
                a.maintenance_reason,a.archived+0 AS archived,u.full_name AS driver,t.name AS team,
                DATE_FORMAT(a.created_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS created_at
            FROM ambulances a LEFT JOIN users u ON u.id=a.paramedic_user_id
            LEFT JOIN medical_teams t ON t.id=a.team_id
            WHERE a.hospital_id=1 AND a.qr_key=? AND (? OR a.paramedic_user_id=?)
            """,key,a.dispatcher(),actor);
        if(vehicles.isEmpty()) throw ApiException.notFound("unknown_vehicle","Véhicule introuvable ou accès non autorisé.");
        var vehicle=vehicles.getFirst();
        long id=number(vehicle,"id");
        vehicle.remove("id");
        vehicle.put("events",db.queryForList("""
            SELECT category,detail,DATE_FORMAT(occurred_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS at_time
            FROM vehicle_events WHERE ambulance_id=? ORDER BY id DESC
            """,id));
        vehicle.put("missions",db.queryForList("""
            SELECT status,DATE_FORMAT(assigned_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS assigned_at,
                DATE_FORMAT(completed_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS completed_at
            FROM ambulance_missions WHERE ambulance_id=? AND (? OR active_flag=1)
            """,id,a.dispatcher()));
        vehicle.put("logbook",db.queryForList("""
            SELECT kind,odometer,fuel_level,litres,amount,due_km,DATE_FORMAT(due_date,'%Y-%m-%d') AS due_date,
                DATE_FORMAT(recorded_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS recorded_at
            FROM vehicle_logbook WHERE ambulance_id=? AND kind IN ('reading','fuel','oil','service') ORDER BY id DESC
            """,id));
        vehicle.put("equipment",db.queryForList("""
            SELECT name,quantity,operational+0 AS operational,DATE_FORMAT(created_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS created_at,
                DATE_FORMAT(checked_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS checked_at
            FROM ambulance_equipment WHERE ambulance_id=?
            """,id));
        vehicle.put("slots",db.queryForList("""
            SELECT DATE_FORMAT(start_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS start_at,
                DATE_FORMAT(end_at,'%Y-%m-%dT%H:%i:%s.%fZ') AS end_at
            FROM availability_slots WHERE ambulance_id=?
            """,id));
        return vehicle;
    }

    private void event(long vehicle,String category,String detail) {
        db.update("INSERT INTO vehicle_events(ambulance_id,category,detail,occurred_at) VALUES(?,?,?,UTC_TIMESTAMP(6))",
                vehicle,category,detail);
    }

    public long execute(long actor, String action, Command c) {
        try {
            if (c.id()!=null) required(c.version());
            var a = access(actor,true);
            long result=switch(action) {
                case "team","deleteTeam" -> team(a,action,c);
                case "createDriver" -> {
                    allow(a.admin());
                    check(c.id()==null && Boolean.TRUE.equals(c.approved()));
                    yield createDriver(c).profileId();
                }
                case "profile","archiveProfile","deleteProfile","approve" -> profile(a,action,c);
                case "equipment","deleteEquipment","slot","deleteSlot" -> item(a,action,c);
                case "vehicle","assign","createAndAssign","availability","archive" -> vehicle(a,action,c);
                case "reserve" -> reserve(actor,required(c.id()),required(c.version()),required(c.sosId()));
                case "advance" -> advance(actor,required(c.id()),required(c.version()),c.status());
                default -> throw invalid();
            };
            switch(action) {
                case "vehicle","assign","createAndAssign" -> {
                    String summary=db.queryForObject("""
                        SELECT CONCAT(a.label,' · ',a.plate_number,' · ',COALESCE(a.governorate,'Secteur non renseigné'),
                            ' · ',COALESCE(t.name,'Équipe non affectée'),' · ',COALESCE(u.full_name,'Conducteur non affecté'))
                        FROM ambulances a LEFT JOIN medical_teams t ON t.id=a.team_id LEFT JOIN users u ON u.id=a.paramedic_user_id
                        WHERE a.id=?
                        """,String.class,result);
                    event(result,action.equals("vehicle")?"vehicle":"crew",summary);
                }
                case "availability" -> event(result,"availability",switch(c.status()){
                    case "MAINTENANCE" -> "Maintenance · "+c.reason().strip();
                    case "AVAILABLE" -> "Remise en service";
                    default -> "Mise hors service";
                });
                case "archive" -> event(result,"vehicle","Véhicule archivé");
                case "advance" -> {
                    if(!Set.of("CANCELLED","COMPLETED").contains(c.status()))
                        event(db.queryForObject("SELECT ambulance_id FROM ambulance_missions WHERE id=?",Long.class,result),"step",c.status());
                }
            }
            return result;
        } catch (DataIntegrityViolationException ex) {
            throw ApiException.conflict("duplicate","Immatriculation, identifiant ou affectation déjà utilisés.");
        }
    }

    private record Driver(long userId,long profileId) {}

    // Fiche de flotte sans accès à la connexion.
    private Driver createDriver(Command c) {
        long user=insert("""
            INSERT INTO users(full_name,email,password_hash,role,created_at)
            VALUES(?,?,'!','PARAMEDIC',UTC_TIMESTAMP(6))
            """,text(c.name(),120),UUID.randomUUID()+"@fleet.invalid");
        long profile=insert("""
            INSERT INTO paramedic_profiles(hospital_id,user_id,professional_id,qualification,approved,created_at,updated_at)
            VALUES(1,?,?,?,1,UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))
            """,user,text(c.professionalId(),60),optional(c.qualification(),120));
        return new Driver(user,profile);
    }

    private long profile(Access a, String action, Command c) {
        if (c.id()==null) {
            allow(a.admin() && action.equals("profile"));
            check(count("SELECT COUNT(*) FROM users WHERE id=? AND role='PARAMEDIC'",required(c.userId()))==1);
            return insert("""
                INSERT INTO paramedic_profiles(hospital_id,user_id,professional_id,qualification,created_at,updated_at)
                VALUES(1,?,?,?,UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))
                """,c.userId(),text(c.professionalId(),60),optional(c.qualification(),120));
        }
        var p = row("paramedic_profiles",c.id(),c.version());
        long user = number(p,"user_id");
        if (action.equals("profile")) {
            allow(a.admin() || user==a.id());
            if (c.name()!=null) {
                allow(a.admin() && count("SELECT COUNT(*) FROM users WHERE id=? AND role='PARAMEDIC' AND password_hash='!' AND email LIKE '%@fleet.invalid'",user)==1);
                db.update("UPDATE users SET full_name=? WHERE id=?",text(c.name(),120),user);
            }
            db.update("UPDATE paramedic_profiles SET professional_id=?,qualification=?"+BUMP,
                    text(c.professionalId(),60),optional(c.qualification(),120),c.id());
        } else {
            allow(a.admin());
            boolean archive = action.equals("archiveProfile");
            boolean delete = action.equals("deleteProfile");
            boolean approved = !archive && !delete && required(c.approved());
            if (!approved) {
                if (count("SELECT COUNT(*) FROM ambulances WHERE paramedic_user_id=? AND status='ASSIGNED'",user)>0)
                    throw ApiException.conflict("mission_active","Cet ambulancier est en mission. Attendez sa clôture.");
                for (Long vehicle:db.queryForList("SELECT id FROM ambulances WHERE hospital_id=1 AND paramedic_user_id=?",Long.class,user))
                    event(vehicle,"crew","Ambulancier détaché");
                db.update("UPDATE ambulances SET paramedic_user_id=NULL,version=version+1,updated_at=UTC_TIMESTAMP(6) WHERE hospital_id=1 AND paramedic_user_id=?",user);
            }
            if (delete) {
                db.update("DELETE FROM paramedic_profiles WHERE hospital_id=1 AND id=?",c.id());
                return c.id();
            }
            db.update("UPDATE paramedic_profiles SET approved=?,archived=?,rejection_reason=?"+BUMP,
                    approved,archive,approved||archive?null:text(c.reason(),255),c.id());
        }
        return c.id();
    }

    private long team(Access a,String action,Command c) {
        allow(a.admin());
        long id;
        if (c.id()!=null) {
            id=c.id();
            row("medical_teams",id,c.version());
            if (count("SELECT COUNT(*) FROM ambulances WHERE team_id=? AND status='ASSIGNED'",id)>0)
                throw ApiException.conflict("mission_active","Équipe en mission. Attendez la clôture.");
            if ("deleteTeam".equals(action)) {
                var vehicles=db.queryForList("SELECT id FROM ambulances WHERE hospital_id=1 AND team_id=? FOR UPDATE",Long.class,id);
                Long assigned=vehicles.isEmpty()?null:vehicles.getFirst();
                if (!Objects.equals(assigned,c.ambulanceId()))
                    throw ApiException.conflict("team_busy","L’affectation a changé. Actualisez la liste.");
                if (assigned!=null) {
                    db.update("UPDATE ambulances SET team_id=NULL"+BUMP,assigned);
                    event(assigned,"crew","Équipe détachée");
                }
                db.update("DELETE FROM medical_teams WHERE id=?",id);
                return id;
            }
            db.update("UPDATE medical_teams SET name=?,version=version+1 WHERE id=?",text(c.name(),80),id);
            db.update("DELETE FROM medical_team_members WHERE team_id=?",id);
        } else {
            if (!"team".equals(action)) throw invalid();
            id=insert("INSERT INTO medical_teams(hospital_id,name) VALUES(1,?)",text(c.name(),80));
        }
        var members=required(c.members());
        if (members.isEmpty() || members.size()>30) throw invalid();
        for (var m:members) {
            required(m);
            db.update("INSERT INTO medical_team_members(team_id,name,specialty) VALUES(?,?,?)",
                    id,text(m.name(),120),text(m.specialty(),60));
        }
        return id;
    }

    private void checkCrew(Command c) {
        if (c.userId()!=null && count("SELECT COUNT(*) FROM ambulances WHERE paramedic_user_id=? AND id<>?",c.userId(),c.id()==null?0L:c.id())>0)
            throw ApiException.conflict("driver_busy","Cet ambulancier est déjà affecté à un autre véhicule. Actualisez la flotte.");
        if (c.teamId()!=null) row("medical_teams",c.teamId(),null);
        if (c.userId()!=null) check(count("""
            SELECT COUNT(*) FROM paramedic_profiles p JOIN users u ON u.id=p.user_id
            WHERE p.user_id=? AND p.hospital_id=1 AND p.approved AND NOT p.archived AND u.role='PARAMEDIC'
            """,c.userId())==1);
    }

    private long vehicle(Access a,String action,Command c) {
        if (action.equals("vehicle")) {
            check(Set.of("BASIC","MEDICALIZED","INTENSIVE_CARE").contains(required(c.vehicleType())));
            String plate=text(c.registration(),20).toUpperCase(Locale.ROOT);
            String label=text(c.label(),60);
            String style=c.bodyStyle();
            if (style!=null && !Set.of("VAN","SEDAN","SUV","PICKUP").contains(style)) {
                throw ApiException.validation(Map.of("bodyStyle","Invalid"));
            }
            String region=optional(c.governorate(),40);
            if (region!=null) {
                var names=db.queryForList("SELECT name FROM governorates WHERE name=?",String.class,region);
                if (names.isEmpty()) throw invalid();
                region=names.getFirst();
            }
            if (c.id()==null) {
                allow(a.admin());
                checkCrew(c);
                return insert("""
                    INSERT INTO ambulances(hospital_id,plate_number,label,vehicle_type,governorate,body_style,team_id,paramedic_user_id,created_at,updated_at)
                    VALUES(1,?,?,?,?,?,?,?,UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))
                    """,plate,label,c.vehicleType(),region,style==null?"VAN":style,c.teamId(),c.userId());
            }
            var current=editable(a,required(c.id()),c.version());
            if (region!=null && !Objects.equals(region,current.get("governorate"))) {
                allow(a.admin());
                check(!"ASSIGNED".equals(current.get("status")));
            }
            db.update("UPDATE ambulances SET plate_number=?,label=?,vehicle_type=?,governorate=COALESCE(?,governorate),body_style=COALESCE(?,body_style)"+BUMP,
                    plate,label,c.vehicleType(),region,style,c.id());
        } else {
            var v=editable(a,required(c.id()),c.version());
            check(!"ASSIGNED".equals(v.get("status")));
            switch(action) {
                case "availability" -> {
                    check(Set.of("AVAILABLE","OUT_OF_SERVICE","MAINTENANCE").contains(required(c.status())));
                    boolean repair="MAINTENANCE".equals(c.status());
                    db.update("UPDATE ambulances SET status=?,maintenance_reason=?"+BUMP,
                            repair?"OUT_OF_SERVICE":c.status(),repair?text(c.reason(),255):null,c.id());
                }
                case "archive" -> {
                    allow(a.admin());
                    db.update("UPDATE ambulances SET archived=1,team_id=NULL,paramedic_user_id=NULL,status='OUT_OF_SERVICE'"+BUMP,c.id());
                }
                case "createAndAssign" -> {
                    allow(a.admin());
                    check(Boolean.TRUE.equals(c.approved()) && v.get("paramedic_user_id")==null);
                    long user=createDriver(c).userId();
                    if (c.teamId()!=null) row("medical_teams",c.teamId(),null);
                    db.update("UPDATE ambulances SET paramedic_user_id=?,team_id=COALESCE(?,team_id)"+BUMP,user,c.teamId(),c.id());
                }
                case "assign" -> {
                    allow(a.admin());
                    checkCrew(c);
                    db.update("UPDATE ambulances SET paramedic_user_id=?,team_id=?"+BUMP,c.userId(),c.teamId(),c.id());
                }
                default -> throw invalid();
            }
        }
        return c.id();
    }

    public long recordEntry(long actor,FleetController.LogEntry e) {
        var a=access(actor,true);
        editable(a,e.id(),e.version());
        String kind=required(e.kind());
        boolean fuel=kind.equals("fuel"), reading=kind.equals("reading");
        boolean service=Set.of("oil","service").contains(kind);
        boolean document=Set.of("insurance","inspection").contains(kind);
        if (!fuel && !reading && !service && !document) throw invalid();
        if (e.undoId()!=null) {
            allow(a.admin());
            Long last=db.queryForObject("SELECT MAX(id) FROM vehicle_logbook WHERE ambulance_id=? AND "+
                    (reading||fuel?"kind IN ('reading','fuel')":"kind=?"),Long.class,
                    reading||fuel?new Object[]{e.id()}:new Object[]{e.id(),kind});
            check(e.undoId().equals(last));
            event(e.id(),"vehicle","Dernière saisie du carnet annulée");
            check(db.update("DELETE FROM vehicle_logbook WHERE id=? AND ambulance_id=? AND kind=?",last,e.id(),kind)==1);
        } else {
            if (reading || fuel) {
                if (required(e.odometer())<0 || e.odometer()>9999999) throw invalid();
                if (count("SELECT COUNT(*) FROM vehicle_logbook WHERE ambulance_id=? AND odometer>?",e.id(),e.odometer())>0)
                    throw ApiException.conflict("odometer","Kilométrage inférieur au dernier relevé.");
                if ((fuel && e.fuelLevel()==null) || (e.fuelLevel()!=null && (e.fuelLevel()<0 || e.fuelLevel()>100))) throw invalid();
                if (fuel && (required(e.litres()).signum()<=0 || e.litres().scale()>3 || e.litres().doubleValue()>=100000
                        || required(e.amount()).signum()<0 || e.amount().scale()>3 || e.amount().doubleValue()>=10000000)) throw invalid();
            } else {
                allow(a.admin());
                if (e.dueDate()==null && (document || e.dueKm()==null)) throw invalid();
                if (service && e.dueKm()!=null && (e.dueKm()<=0 || e.dueKm()>9999999)) throw invalid();
            }
            db.update("""
                INSERT INTO vehicle_logbook(ambulance_id,kind,odometer,fuel_level,litres,amount,due_date,due_km,reference_no,recorded_at,recorded_by)
                VALUES(?,?,?,?,?,?,?,?,?,UTC_TIMESTAMP(6),?)
                """,e.id(),kind,reading||fuel?e.odometer():null,reading||fuel?e.fuelLevel():null,
                    fuel?e.litres():null,fuel?e.amount():null,service||document?e.dueDate():null,
                    service?e.dueKm():null,document?optional(e.referenceNo(),80):null,actor);
        }
        db.update("UPDATE ambulances SET updated_at=UTC_TIMESTAMP(6),version=version+1 WHERE id=?",e.id());
        return e.id();
    }

    private long item(Access a,String action,Command c) {
        long vehicle=required(c.ambulanceId());
        editable(a,vehicle,null);
        boolean equipment=action.equals("equipment") || action.equals("deleteEquipment");
        String table=equipment?"ambulance_equipment":"availability_slots";
        if (c.id()!=null) {
            var item=row(table,c.id(),required(c.version()));
            allow(number(item,"ambulance_id")==vehicle);
            String description=equipment?item.get("quantity")+" × "+item.get("name"):
                    item.get("start_at")+" → "+item.get("end_at")+" UTC";
            event(vehicle,equipment?"equipment":"slot",(action.startsWith("delete")?"Suppression · ":"Ancienne valeur · ")+description);
        }
        if (action.startsWith("delete")) {
            db.update("DELETE FROM "+table+" WHERE id=?",required(c.id()));
        } else if (equipment) {
            var name=text(c.name(),100);
            int quantity=required(c.quantity());
            if (quantity<1 || quantity>999 || (c.checkedAt()!=null && c.checkedAt().isAfter(Instant.now()))) throw invalid();
            var operational=required(c.operational());
            var date=utc(c.checkedAt());
            if (c.id()==null) return insert("""
                INSERT INTO ambulance_equipment(hospital_id,ambulance_id,name,quantity,operational,checked_at,created_at,updated_at)
                VALUES(1,?,?,?,?,?,UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))
                """,vehicle,name,quantity,operational,date);
            db.update("UPDATE ambulance_equipment SET name=?,quantity=?,operational=?,checked_at=?"+BUMP,
                    name,quantity,operational,date,c.id());
        } else {
            var start=utc(required(c.startAt()));
            var end=utc(required(c.endAt()));
            if (!start.isBefore(end)) throw invalid();
            if (count("SELECT COUNT(*) FROM availability_slots WHERE ambulance_id=? AND id<>? AND start_at<? AND end_at>?",
                    vehicle,c.id()==null?0:c.id(),end,start)>0)
                throw ApiException.conflict("overlap","Ce créneau en chevauche un autre.");
            String note=optional(c.note(),255);
            if (c.id()==null) return insert("""
                INSERT INTO availability_slots(hospital_id,ambulance_id,start_at,end_at,note,created_at,updated_at)
                VALUES(1,?,?,?,?,UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))
                """,vehicle,start,end,note);
            db.update("UPDATE availability_slots SET start_at=?,end_at=?,note=?"+BUMP,start,end,note,c.id());
        }
        return c.id();
    }

    public long reserve(long actor,long ambulanceId,long version,long sosId) {
        allow(access(actor,true).dispatcher());
        var v=row("ambulances",ambulanceId,version);
        check("AVAILABLE".equals(v.get("status")) && v.get("paramedic_user_id")!=null);
        check(!db.queryForList("SELECT s.id FROM sos_requests s WHERE s.id=? AND " + ASSIGNABLE
                + " FOR UPDATE",Long.class,sosId).isEmpty());
        db.update("UPDATE ambulances SET status='ASSIGNED'"+BUMP,ambulanceId);
        return insert("""
            INSERT INTO ambulance_missions(sos_request_id,ambulance_id,assigned_by_user_id,destination_hospital_id,assigned_at,updated_at)
            VALUES(?,?,?,1,UTC_TIMESTAMP(6),UTC_TIMESTAMP(6))
            """,sosId,ambulanceId,actor);
    }

    public long advance(long actor,long missionId,long version,String next) {
        var a=access(actor,true);
        var m=row("ambulance_missions",missionId,version);
        long vehicle=number(m,"ambulance_id");
        var v=row("ambulances",vehicle,null);
        allow(a.dispatcher() || Objects.equals(v.get("paramedic_user_id"),actor));
        required(next);
        String old=m.get("status").toString();
        boolean cancel="CANCELLED".equals(next);
        boolean finish="COMPLETED".equals(next);
        check(m.get("active_flag")!=null && (cancel || STEPS.indexOf(next)==STEPS.indexOf(old)+1));
        long request=number(m,"sos_request_id");
        db.update("UPDATE ambulance_missions SET status=?,completed_at=IF(?,UTC_TIMESTAMP(6),NULL)"+BUMP,
                next,cancel||finish,missionId);
        if (cancel || finish) db.update("UPDATE ambulances SET status='AVAILABLE'"+BUMP,vehicle);
        if (finish || "EN_ROUTE".equals(next) || (cancel && !old.equals("ASSIGNED"))) {
            SosStatus status=finish?SosStatus.COMPLETED:cancel?SosStatus.ACCEPTED:SosStatus.IN_PROGRESS;
            sos.fromMission(actor,request,new UpdateSosStatusRequest(status,"Mission #"+missionId+" • "+next));
        }
        return missionId;
    }

    private Map<String,Object> editable(Access a,long id,Long version) {
        var v=row("ambulances",id,version);
        allow(a.admin() || Objects.equals(v.get("paramedic_user_id"),a.id()));
        return v;
    }

    // Le nom de table vient exclusivement des constantes internes.
    private Map<String,Object> row(String table,long id,Long version) {
        String filter=switch(table) {
            case "ambulance_missions" -> " AND destination_hospital_id=1";
            case "ambulances","paramedic_profiles" -> " AND hospital_id=1 AND NOT archived";
            default -> " AND hospital_id=1";
        };
        var rows=db.queryForList("SELECT * FROM "+table+" WHERE id=?"+filter+" FOR UPDATE",id);
        if (rows.isEmpty()) throw ApiException.notFound("not_found","Élément introuvable.");
        var result=rows.getFirst();
        if (version!=null && number(result,"version")!=version)
            throw ApiException.conflict("version_conflict","Modification concurrente. Actualisez la fiche.");
        return result;
    }

    private long insert(String sql,Object...args) {
        db.update(sql,args);
        return db.queryForObject("SELECT LAST_INSERT_ID()",Long.class);
    }
    private long count(String sql,Object...args) { return db.queryForObject(sql,Long.class,args); }
    private static long number(Map<String,Object> row,String key) { return ((Number)row.get(key)).longValue(); }
    private static LocalDateTime utc(Instant value) {
        return value==null?null:LocalDateTime.ofInstant(value,ZoneOffset.UTC).truncatedTo(java.time.temporal.ChronoUnit.MICROS);
    }
    private static String optional(String s,int limit) { return s==null||s.isBlank()?null:text(s,limit); }
    private static String text(String s,int limit) {
        if (required(s).isBlank() || s.strip().length()>limit) throw invalid();
        return s.strip();
    }
    private static <T> T required(T v) { if (v==null) throw invalid(); return v; }
    private static ApiException invalid() {
        return new ApiException(HttpStatus.BAD_REQUEST,"invalid_field","Vérifiez les champs et les dates.");
    }
    private static void allow(boolean ok) {
        if (!ok) throw new ApiException(HttpStatus.FORBIDDEN,"forbidden","Accès réservé au personnel autorisé.");
    }
    private static void check(boolean ok) {
        if (!ok) throw ApiException.conflict("unavailable","État incompatible. Vérifiez la disponibilité et l’affectation.");
    }
}

