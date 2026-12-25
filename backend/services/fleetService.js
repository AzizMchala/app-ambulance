const crypto = require('crypto');
const { db, sql, inTransaction } = require('../config/database');
const { ApiError } = require('../middlewares/errorHandler');
const { isRecordId, isUuid } = require('../utils/ids');
const { followMission } = require('./sosService');

// Parc du site principal. Les réponses gardent les noms de colonnes attendus par l'application.
const SITE = 1;
const STEPS = ['ASSIGNED', 'EN_ROUTE', 'ON_SITE', 'TRANSPORTING', 'ARRIVED', 'COMPLETED'];
const CLOSED = ['COMPLETED', 'CANCELLED'];
const LOCAL_DOMAIN = '@fleet.invalid';

const BUMP = sql`, updated_at = now(), version = version + 1`;
const IS_ACTIVE = sql`m.status NOT IN ('COMPLETED', 'CANCELLED')`;
// L'hôpital peut démarrer le SOS avant d'attribuer un véhicule.
const ASSIGNABLE = sql`s.status IN ('ACCEPTED', 'IN_PROGRESS')
  AND NOT EXISTS (SELECT 1 FROM ambulance_missions m WHERE m.sos_request_id = s.id AND ${IS_ACTIVE})`;

// Noms de table fixes : ils ne viennent jamais d'une requête.
const TABLES = {
  ambulances: sql`ambulances WHERE hospital_id = ${SITE} AND NOT archived`,
  profiles: sql`paramedic_profiles WHERE hospital_id = ${SITE} AND NOT archived`,
  teams: sql`medical_teams WHERE hospital_id = ${SITE}`,
  missions: sql`ambulance_missions WHERE destination_hospital_id = ${SITE}`,
  equipment: sql`ambulance_equipment WHERE hospital_id = ${SITE}`,
  slots: sql`availability_slots WHERE hospital_id = ${SITE}`
};

const invalid = () => new ApiError(400, 'invalid_field', 'Vérifiez les champs et les dates.');

function allow(condition) {
  if (!condition) throw new ApiError(403, 'forbidden', 'Accès réservé au personnel autorisé.');
}

function check(condition) {
  if (!condition) {
    throw ApiError.conflict('unavailable', 'État incompatible. Vérifiez la disponibilité et l’affectation.');
  }
}

const ensure = (condition) => {
  if (!condition) throw invalid();
};

function required(value) {
  ensure(value !== undefined && value !== null);
  return value;
}

function text(value, limit) {
  ensure(typeof value === 'string' && value.trim().length > 0 && value.trim().length <= limit);
  return value.trim();
}

const optionalText = (value, limit) => (value == null || value === '' || String(value).trim() === '' ? null : text(value, limit));

function recordId(value) {
  ensure(isRecordId(required(value)));
  return Number(value);
}

const optionalId = (value) => (value == null ? null : recordId(value));

function integer(value, min, max) {
  ensure(Number.isInteger(value) && value >= min && value <= max);
  return value;
}

function decimal(value, min, max) {
  const number = Number(required(value));
  ensure(Number.isFinite(number) && number >= min && number < max && Math.abs(number * 1000 - Math.round(number * 1000)) < 1e-6);
  return number;
}

function instant(value) {
  const time = typeof value === 'string' ? Date.parse(value) : NaN;
  ensure(!Number.isNaN(time));
  return new Date(time);
}

function day(value) {
  if (value == null) return null;
  ensure(typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value));
  const date = new Date(`${value}T00:00:00Z`);
  ensure(!Number.isNaN(date.getTime()) && date.toISOString().startsWith(value));
  return value;
}

/** Droits sur le parc. En écriture, les commandes du site partagent un verrou et passent une par une. */
async function access(tx, user, write) {
  if (write) await tx.one`SELECT id FROM hospitals WHERE id = ${SITE} AND is_active FOR UPDATE`;
  if (user.role === 'ADMIN') return { id: user.id, admin: true, dispatcher: true };
  if (user.role === 'RESPONDER') {
    const manager = await tx.one`SELECT user_id FROM fleet_admins WHERE user_id = ${user.id}`;
    return { id: user.id, admin: manager !== null, dispatcher: true };
  }
  const profile = await tx.one`SELECT archived FROM paramedic_profiles WHERE user_id = ${user.id} AND hospital_id = ${SITE}`;
  allow(user.role === 'PARAMEDIC' && !profile?.archived);
  return { id: user.id, admin: false, dispatcher: false };
}

async function lockRow(tx, table, id, version) {
  const row = await tx.one`SELECT * FROM ${TABLES[table]} AND id = ${recordId(id)} FOR UPDATE`;
  if (!row) throw ApiError.notFound('not_found', 'Élément introuvable.');
  if (version != null && row.version !== version) {
    throw ApiError.conflict('version_conflict', 'Modification concurrente. Actualisez la fiche.');
  }
  return row;
}

async function editable(tx, who, id, version) {
  const vehicle = await lockRow(tx, 'ambulances', id, version);
  allow(who.admin || vehicle.paramedic_user_id === who.id);
  return vehicle;
}

const event = (tx, vehicle, category, detail) =>
  tx.run`INSERT INTO vehicle_events (ambulance_id, category, detail) VALUES (${vehicle}, ${category}, ${detail})`;

const exists = async (promise) => (await promise) !== null;

// ---------------------------------------------------------------- Lecture

const missionsOf = (tx, who) => tx.rows`
  SELECT m.id, m.ambulance_id, m.sos_request_id, m.status, m.version, m.assigned_at, m.completed_at,
         CASE WHEN ${IS_ACTIVE} THEN 1 END AS active_flag,
         a.label AS vehicle_label, a.plate_number,
         CASE WHEN ${IS_ACTIVE} THEN s.address END AS address,
         CASE WHEN ${IS_ACTIVE} THEN s.latitude END AS latitude,
         CASE WHEN ${IS_ACTIVE} THEN s.longitude END AS longitude
  FROM ambulance_missions m
  JOIN ambulances a ON a.id = m.ambulance_id
  JOIN sos_requests s ON s.id = m.sos_request_id
  WHERE a.hospital_id = ${SITE} AND (${who.dispatcher} OR (a.paramedic_user_id = ${who.id} AND ${IS_ACTIVE}))
  ORDER BY m.id DESC`;

/** Un ambulancier ne voit que son véhicule ; l'hôpital voit tout le parc. */
function snapshot(user) {
  return inTransaction(async (tx) => {
    const who = await access(tx, user, false);
    const all = who.dispatcher;
    const visible = sql`SELECT a.id FROM ambulances a
      WHERE a.hospital_id = ${SITE} AND NOT a.archived AND (${all} OR a.paramedic_user_id = ${who.id})`;
    const visibleTeams = sql`t.hospital_id = ${SITE} AND (${all} OR t.id IN (
      SELECT a.team_id FROM ambulances a WHERE a.id IN (${visible})))`;

    const teams = await tx.rows`SELECT t.id, t.name, t.version FROM medical_teams t WHERE ${visibleTeams} ORDER BY t.name`;
    const members = await tx.rows`SELECT m.team_id, m.name, m.specialty FROM medical_team_members m
      JOIN medical_teams t ON t.id = m.team_id WHERE ${visibleTeams} ORDER BY m.id`;

    return {
      admin: who.admin,
      dispatcher: who.dispatcher,
      vehicles: await tx.rows`
        SELECT id, qr_key, plate_number, label, vehicle_type, body_style,
               CASE WHEN maintenance_reason IS NULL THEN status ELSE 'MAINTENANCE' END AS status,
               maintenance_reason, paramedic_user_id, team_id, version, governorate
        FROM ambulances WHERE id IN (${visible}) ORDER BY label, id`,
      teams: teams.map((team) => ({ ...team, members: members.filter((member) => member.team_id === team.id) })),
      profiles: await tx.rows`
        SELECT p.id, p.user_id, u.full_name, p.professional_id, p.qualification, p.approved::int AS approved,
               p.rejection_reason, p.version, (u.email LIKE ${`%${LOCAL_DOMAIN}`})::int AS local_driver
        FROM paramedic_profiles p JOIN users u ON u.id = p.user_id
        WHERE p.hospital_id = ${SITE} AND NOT p.archived AND (${all} OR p.user_id = ${who.id}) ORDER BY u.full_name`,
      accounts: who.admin
        ? await tx.rows`SELECT id, full_name FROM users WHERE role = 'PARAMEDIC' AND is_active
            AND id NOT IN (SELECT user_id FROM paramedic_profiles) ORDER BY full_name`
        : [],
      logbook: await tx.rows`
        SELECT id, ambulance_id, kind, odometer, fuel_level, litres::float8 AS litres, amount::float8 AS amount,
               due_km, reference_no, due_date, recorded_at
        FROM vehicle_logbook WHERE ambulance_id IN (${visible}) ORDER BY id DESC`,
      equipment: await tx.rows`
        SELECT id, ambulance_id, name, quantity, operational::int AS operational, checked_at, version
        FROM ambulance_equipment WHERE ambulance_id IN (${visible}) ORDER BY id`,
      slots: await tx.rows`
        SELECT id, ambulance_id, note, version, start_at, end_at
        FROM availability_slots WHERE ambulance_id IN (${visible}) ORDER BY start_at`,
      missions: await missionsOf(tx, who),
      requests: who.dispatcher
        ? await tx.rows`SELECT s.id, s.address, s.status, s.created_at FROM sos_requests s
            WHERE ${ASSIGNABLE} ORDER BY s.created_at DESC, s.id DESC`
        : []
    };
  });
}

const missions = async (user) => missionsOf(db, await access(db, user, false));

/** Carnet complet d'un véhicule, ouvert par son QR code. */
async function history(user, key) {
  const who = await access(db, user, false);
  const vehicle = isUuid(key)
    ? await db.one`
        SELECT a.id, a.label, a.plate_number, a.body_style, a.governorate, a.vehicle_type, a.status, a.maintenance_reason,
               a.archived::int AS archived, u.full_name AS driver, t.name AS team, a.created_at
        FROM ambulances a LEFT JOIN users u ON u.id = a.paramedic_user_id LEFT JOIN medical_teams t ON t.id = a.team_id
        WHERE a.hospital_id = ${SITE} AND a.qr_key = ${key} AND (${who.dispatcher} OR a.paramedic_user_id = ${who.id})`
    : null;
  if (!vehicle) throw ApiError.notFound('unknown_vehicle', 'Véhicule introuvable ou accès non autorisé.');
  const { id, ...details } = vehicle;
  return {
    ...details,
    events: await db.rows`SELECT category, detail, occurred_at AS at_time FROM vehicle_events
      WHERE ambulance_id = ${id} ORDER BY id DESC`,
    missions: await db.rows`SELECT m.status, m.assigned_at, m.completed_at FROM ambulance_missions m
      WHERE m.ambulance_id = ${id} AND (${who.dispatcher} OR ${IS_ACTIVE}) ORDER BY m.id DESC`,
    logbook: await db.rows`SELECT kind, odometer, fuel_level, litres::float8 AS litres, amount::float8 AS amount,
      due_km, due_date, recorded_at FROM vehicle_logbook
      WHERE ambulance_id = ${id} AND kind IN ('reading', 'fuel', 'oil', 'service') ORDER BY id DESC`,
    equipment: await db.rows`SELECT name, quantity, operational::int AS operational, created_at, checked_at
      FROM ambulance_equipment WHERE ambulance_id = ${id} ORDER BY id`,
    slots: await db.rows`SELECT start_at, end_at FROM availability_slots WHERE ambulance_id = ${id} ORDER BY start_at`
  };
}

/** Vue du patient avant l'envoi du SOS : aucun identifiant, nom de soignant ni trajet. */
async function availableForPatients() {
  const vehicles = await db.rows`
    SELECT a.id, a.label, a.governorate, a.body_style, a.vehicle_type, a.team_id
    FROM ambulances a
    JOIN hospitals h ON h.id = a.hospital_id AND h.is_active
    JOIN paramedic_profiles p ON p.user_id = a.paramedic_user_id AND p.approved AND NOT p.archived
    WHERE a.hospital_id = ${SITE} AND NOT a.archived AND a.status = 'AVAILABLE'
    ORDER BY a.governorate, a.label, a.id`;
  const equipment = await db.rows`SELECT ambulance_id, name, sum(quantity) AS quantity FROM ambulance_equipment
    WHERE operational AND ambulance_id = ANY(${vehicles.map((vehicle) => vehicle.id)}::bigint[])
    GROUP BY ambulance_id, name ORDER BY name`;
  const specialties = await db.rows`SELECT team_id, specialty AS name, count(*) AS quantity FROM medical_team_members
    WHERE team_id = ANY(${vehicles.map((vehicle) => vehicle.team_id)}::bigint[])
    GROUP BY team_id, specialty ORDER BY specialty`;
  const details = (items) => items.map(({ name, quantity }) => ({ name, quantity }));
  return vehicles.map((vehicle) => ({
    label: vehicle.label,
    governorate: vehicle.governorate,
    bodyStyle: vehicle.body_style,
    vehicleType: vehicle.vehicle_type,
    specialties: details(specialties.filter((item) => item.team_id === vehicle.team_id)),
    equipment: details(equipment.filter((item) => item.ambulance_id === vehicle.id))
  }));
}

// ---------------------------------------------------------------- Commandes

/** Fiche de conducteur sans accès à l'application : « ! » n'est l'empreinte d'aucun mot de passe. */
async function createDriver(tx, c) {
  const user = await tx.one`INSERT INTO users (full_name, email, password_hash, role)
    VALUES (${text(c.name, 120)}, ${crypto.randomUUID() + LOCAL_DOMAIN}, '!', 'PARAMEDIC') RETURNING id`;
  const profile = await tx.one`INSERT INTO paramedic_profiles (hospital_id, user_id, professional_id, qualification, approved)
    VALUES (${SITE}, ${user.id}, ${text(c.professionalId, 60)}, ${optionalText(c.qualification, 120)}, TRUE) RETURNING id`;
  return { userId: user.id, profileId: profile.id };
}

async function saveProfile(tx, who, c) {
  if (c.id == null) {
    allow(who.admin);
    const userId = recordId(c.userId);
    check(await exists(tx.one`SELECT id FROM users WHERE id = ${userId} AND role = 'PARAMEDIC'`));
    const created = await tx.one`INSERT INTO paramedic_profiles (hospital_id, user_id, professional_id, qualification)
      VALUES (${SITE}, ${userId}, ${text(c.professionalId, 60)}, ${optionalText(c.qualification, 120)}) RETURNING id`;
    return created.id;
  }
  const profile = await lockRow(tx, 'profiles', c.id, c.version);
  allow(who.admin || profile.user_id === who.id);
  if (c.name != null) {
    // Seul le nom d'une fiche locale se modifie ici : un compte réel gère le sien.
    allow(who.admin);
    allow((await tx.run`UPDATE users SET full_name = ${text(c.name, 120)}, updated_at = now()
      WHERE id = ${profile.user_id} AND email LIKE ${`%${LOCAL_DOMAIN}`}`) === 1);
  }
  await tx.run`UPDATE paramedic_profiles SET professional_id = ${text(c.professionalId, 60)},
    qualification = ${optionalText(c.qualification, 120)} ${BUMP} WHERE id = ${profile.id}`;
  return profile.id;
}

async function reviewProfile(tx, who, action, c) {
  allow(who.admin);
  const profile = await lockRow(tx, 'profiles', c.id, c.version);
  const archive = action === 'archiveProfile';
  const approved = action === 'approve' && required(c.approved) === true;
  if (!approved) {
    const vehicles = await tx.rows`SELECT id, status FROM ambulances
      WHERE hospital_id = ${SITE} AND paramedic_user_id = ${profile.user_id} FOR UPDATE`;
    if (vehicles.some((vehicle) => vehicle.status === 'ASSIGNED')) {
      throw ApiError.conflict('mission_active', 'Cet ambulancier est en mission. Attendez sa clôture.');
    }
    for (const vehicle of vehicles) {
      await event(tx, vehicle.id, 'crew', 'Ambulancier détaché');
      await tx.run`UPDATE ambulances SET paramedic_user_id = NULL ${BUMP} WHERE id = ${vehicle.id}`;
    }
  }
  if (action === 'deleteProfile') {
    await tx.run`DELETE FROM paramedic_profiles WHERE id = ${profile.id}`;
  } else {
    await tx.run`UPDATE paramedic_profiles SET approved = ${approved}, archived = ${archive},
      rejection_reason = ${approved || archive ? null : text(c.reason, 255)} ${BUMP} WHERE id = ${profile.id}`;
  }
  return profile.id;
}

async function lockFreeTeam(tx, c) {
  const team = await lockRow(tx, 'teams', c.id, c.version);
  if (await exists(tx.one`SELECT id FROM ambulances WHERE team_id = ${team.id} AND status = 'ASSIGNED'`)) {
    throw ApiError.conflict('mission_active', 'Équipe en mission. Attendez la clôture.');
  }
  return team;
}

async function saveTeam(tx, who, c) {
  allow(who.admin);
  const members = required(c.members);
  ensure(Array.isArray(members) && members.length >= 1 && members.length <= 30);
  const name = text(c.name, 80);
  let id;
  if (c.id == null) {
    ({ id } = await tx.one`INSERT INTO medical_teams (hospital_id, name) VALUES (${SITE}, ${name}) RETURNING id`);
  } else {
    ({ id } = await lockFreeTeam(tx, c));
    await tx.run`UPDATE medical_teams SET name = ${name}, version = version + 1 WHERE id = ${id}`;
    await tx.run`DELETE FROM medical_team_members WHERE team_id = ${id}`;
  }
  for (const member of members) {
    await tx.run`INSERT INTO medical_team_members (team_id, name, specialty)
      VALUES (${id}, ${text(member?.name, 120)}, ${text(member?.specialty, 60)})`;
  }
  return id;
}

async function deleteTeam(tx, who, c) {
  allow(who.admin);
  const { id } = await lockFreeTeam(tx, c);
  const vehicle = await tx.one`SELECT id FROM ambulances WHERE hospital_id = ${SITE} AND team_id = ${id} FOR UPDATE`;
  if ((vehicle?.id ?? null) !== optionalId(c.ambulanceId)) {
    throw ApiError.conflict('team_busy', 'L’affectation a changé. Actualisez la liste.');
  }
  if (vehicle) {
    await tx.run`UPDATE ambulances SET team_id = NULL ${BUMP} WHERE id = ${vehicle.id}`;
    await event(tx, vehicle.id, 'crew', 'Équipe détachée');
  }
  await tx.run`DELETE FROM medical_teams WHERE id = ${id}`;
  return id;
}

async function readCrew(tx, c) {
  const userId = optionalId(c.userId);
  const teamId = optionalId(c.teamId);
  if (userId !== null) {
    if (await exists(tx.one`SELECT id FROM ambulances WHERE paramedic_user_id = ${userId} AND id <> ${c.id ?? 0}`)) {
      throw ApiError.conflict('driver_busy', 'Cet ambulancier est déjà affecté à un autre véhicule. Actualisez la flotte.');
    }
    check(await exists(tx.one`SELECT p.id FROM paramedic_profiles p JOIN users u ON u.id = p.user_id
      WHERE p.user_id = ${userId} AND p.hospital_id = ${SITE} AND p.approved AND NOT p.archived AND u.role = 'PARAMEDIC'`));
  }
  if (teamId !== null) await lockRow(tx, 'teams', teamId);
  return { userId, teamId };
}

async function saveVehicle(tx, who, c) {
  check(['BASIC', 'MEDICALIZED', 'INTENSIVE_CARE'].includes(required(c.vehicleType)));
  const plate = text(c.registration, 20).toUpperCase();
  const label = text(c.label, 60);
  const style = c.bodyStyle ?? null;
  if (style !== null && !['VAN', 'SEDAN', 'SUV', 'PICKUP'].includes(style)) {
    throw ApiError.validation({ bodyStyle: 'Invalid' });
  }
  const region = optionalText(c.governorate, 40);
  if (region !== null) ensure(await exists(tx.one`SELECT code FROM governorates WHERE name = ${region}`));

  if (c.id == null) {
    allow(who.admin);
    const { userId, teamId } = await readCrew(tx, c);
    const created = await tx.one`INSERT INTO ambulances
      (hospital_id, plate_number, label, vehicle_type, governorate, body_style, team_id, paramedic_user_id)
      VALUES (${SITE}, ${plate}, ${label}, ${c.vehicleType}, ${region}, ${style ?? 'VAN'}, ${teamId}, ${userId}) RETURNING id`;
    return created.id;
  }
  const current = await editable(tx, who, c.id, c.version);
  if (region !== null && region !== current.governorate) {
    allow(who.admin);
    check(current.status !== 'ASSIGNED');
  }
  await tx.run`UPDATE ambulances SET plate_number = ${plate}, label = ${label}, vehicle_type = ${c.vehicleType},
    governorate = COALESCE(${region}, governorate), body_style = COALESCE(${style}, body_style) ${BUMP} WHERE id = ${current.id}`;
  return current.id;
}

async function changeVehicle(tx, who, action, c) {
  const vehicle = await editable(tx, who, c.id, c.version);
  check(vehicle.status !== 'ASSIGNED');
  if (action === 'availability') {
    check(['AVAILABLE', 'OUT_OF_SERVICE', 'MAINTENANCE'].includes(required(c.status)));
    const repair = c.status === 'MAINTENANCE';
    await tx.run`UPDATE ambulances SET status = ${repair ? 'OUT_OF_SERVICE' : c.status},
      maintenance_reason = ${repair ? text(c.reason, 255) : null} ${BUMP} WHERE id = ${vehicle.id}`;
    return vehicle.id;
  }
  allow(who.admin);
  if (action === 'archive') {
    await tx.run`UPDATE ambulances SET archived = TRUE, team_id = NULL, paramedic_user_id = NULL,
      status = 'OUT_OF_SERVICE' ${BUMP} WHERE id = ${vehicle.id}`;
  } else if (action === 'createAndAssign') {
    check(c.approved === true && vehicle.paramedic_user_id === null);
    const { userId } = await createDriver(tx, c);
    const teamId = optionalId(c.teamId);
    if (teamId !== null) await lockRow(tx, 'teams', teamId);
    await tx.run`UPDATE ambulances SET paramedic_user_id = ${userId}, team_id = COALESCE(${teamId}, team_id) ${BUMP}
      WHERE id = ${vehicle.id}`;
  } else {
    const { userId, teamId } = await readCrew(tx, c);
    await tx.run`UPDATE ambulances SET paramedic_user_id = ${userId}, team_id = ${teamId} ${BUMP} WHERE id = ${vehicle.id}`;
  }
  return vehicle.id;
}

async function saveEquipment(tx, who, c) {
  const vehicleId = recordId(c.ambulanceId);
  await editable(tx, who, vehicleId);
  const name = text(c.name, 100);
  const quantity = integer(c.quantity, 1, 999);
  ensure(typeof c.operational === 'boolean');
  const checkedAt = c.checkedAt == null ? null : instant(c.checkedAt);
  ensure(checkedAt === null || checkedAt <= new Date());
  if (c.id == null) {
    const created = await tx.one`INSERT INTO ambulance_equipment (hospital_id, ambulance_id, name, quantity, operational, checked_at)
      VALUES (${SITE}, ${vehicleId}, ${name}, ${quantity}, ${c.operational}, ${checkedAt}) RETURNING id`;
    return created.id;
  }
  const item = await lockItem(tx, 'equipment', vehicleId, c, 'Ancienne valeur');
  await tx.run`UPDATE ambulance_equipment SET name = ${name}, quantity = ${quantity}, operational = ${c.operational},
    checked_at = ${checkedAt} ${BUMP} WHERE id = ${item.id}`;
  return item.id;
}

async function saveSlot(tx, who, c) {
  const vehicleId = recordId(c.ambulanceId);
  await editable(tx, who, vehicleId);
  const start = instant(c.startAt);
  const end = instant(c.endAt);
  ensure(start < end);
  const note = optionalText(c.note, 255);
  if (await exists(tx.one`SELECT id FROM availability_slots WHERE ambulance_id = ${vehicleId}
      AND id <> ${c.id ?? 0} AND start_at < ${end} AND end_at > ${start} LIMIT 1`)) {
    throw ApiError.conflict('overlap', 'Ce créneau en chevauche un autre.');
  }
  if (c.id == null) {
    const created = await tx.one`INSERT INTO availability_slots (hospital_id, ambulance_id, start_at, end_at, note)
      VALUES (${SITE}, ${vehicleId}, ${start}, ${end}, ${note}) RETURNING id`;
    return created.id;
  }
  const item = await lockItem(tx, 'slots', vehicleId, c, 'Ancienne valeur');
  await tx.run`UPDATE availability_slots SET start_at = ${start}, end_at = ${end}, note = ${note} ${BUMP} WHERE id = ${item.id}`;
  return item.id;
}

/** Verrouille un équipement ou un créneau et garde son ancienne valeur dans l'historique du véhicule. */
async function lockItem(tx, table, vehicleId, c, prefix) {
  const item = await lockRow(tx, table, c.id, required(c.version));
  allow(item.ambulance_id === vehicleId);
  const utc = (date) => date.toISOString().slice(0, 16).replace('T', ' ');
  const description = table === 'equipment'
    ? `${item.quantity} × ${item.name}`
    : `${utc(item.start_at)} → ${utc(item.end_at)} UTC`;
  await event(tx, vehicleId, table === 'equipment' ? 'equipment' : 'slot', `${prefix} · ${description}`);
  return item;
}

async function deleteItem(tx, who, table, c) {
  const vehicleId = recordId(c.ambulanceId);
  await editable(tx, who, vehicleId);
  const item = await lockItem(tx, table, vehicleId, c, 'Suppression');
  if (table === 'equipment') await tx.run`DELETE FROM ambulance_equipment WHERE id = ${item.id}`;
  else await tx.run`DELETE FROM availability_slots WHERE id = ${item.id}`;
  return item.id;
}

/** Attribue une ambulance disponible à un SOS accepté. */
async function reserve(tx, who, c) {
  allow(who.dispatcher);
  const vehicle = await lockRow(tx, 'ambulances', c.id, c.version);
  check(vehicle.status === 'AVAILABLE' && vehicle.paramedic_user_id !== null);
  const sosId = recordId(c.sosId);
  await tx.one`SELECT id FROM sos_requests WHERE id = ${sosId} FOR UPDATE`;
  check(await exists(tx.one`SELECT s.id FROM sos_requests s WHERE s.id = ${sosId} AND ${ASSIGNABLE}`));
  await tx.run`UPDATE ambulances SET status = 'ASSIGNED' ${BUMP} WHERE id = ${vehicle.id}`;
  const mission = await tx.one`INSERT INTO ambulance_missions
    (sos_request_id, ambulance_id, assigned_by_user_id, destination_hospital_id, paramedic_user_id)
    VALUES (${sosId}, ${vehicle.id}, ${who.id}, ${SITE}, ${vehicle.paramedic_user_id}) RETURNING id`;
  return mission.id;
}

/** Étape suivante (sans en sauter) ou annulation. Le SOS du patient suit dans la même transaction. */
async function advance(tx, who, c) {
  const mission = await lockRow(tx, 'missions', c.id, c.version);
  const vehicle = await lockRow(tx, 'ambulances', mission.ambulance_id);
  allow(who.dispatcher || vehicle.paramedic_user_id === who.id);
  const next = required(c.status);
  const cancel = next === 'CANCELLED';
  const finish = next === 'COMPLETED';
  check(!CLOSED.includes(mission.status) && (cancel || STEPS.indexOf(next) === STEPS.indexOf(mission.status) + 1));
  const at = (step, column) => (next === step ? sql`now()` : column);
  await tx.run`UPDATE ambulance_missions SET status = ${next},
    departed_at = ${at('EN_ROUTE', sql`departed_at`)},
    on_site_at = ${at('ON_SITE', sql`on_site_at`)},
    transporting_at = ${at('TRANSPORTING', sql`transporting_at`)},
    arrived_at = ${at('ARRIVED', sql`arrived_at`)},
    completed_at = ${cancel || finish ? sql`now()` : sql`completed_at`} ${BUMP} WHERE id = ${mission.id}`;
  if (cancel || finish) await tx.run`UPDATE ambulances SET status = 'AVAILABLE' ${BUMP} WHERE id = ${vehicle.id}`;
  else await event(tx, vehicle.id, 'step', next);
  if (finish || next === 'EN_ROUTE' || (cancel && mission.status !== 'ASSIGNED')) {
    const status = finish ? 'COMPLETED' : cancel ? 'ACCEPTED' : 'IN_PROGRESS';
    const message = finish ? 'Intervention terminée.' : 'Une ambulance est en route.';
    await followMission(tx, who.id, mission.sos_request_id, status, message);
  }
  return mission.id;
}

async function describeVehicle(tx, id, category) {
  const { summary } = await tx.one`
    SELECT concat_ws(' · ', a.label, a.plate_number, COALESCE(a.governorate, 'Secteur non renseigné'),
           COALESCE(t.name, 'Équipe non affectée'), COALESCE(u.full_name, 'Conducteur non affecté')) AS summary
    FROM ambulances a LEFT JOIN medical_teams t ON t.id = a.team_id LEFT JOIN users u ON u.id = a.paramedic_user_id
    WHERE a.id = ${id}`;
  await event(tx, id, category, summary);
}

const AVAILABILITY_EVENTS = {
  MAINTENANCE: (c) => `Maintenance · ${c.reason.trim()}`,
  AVAILABLE: () => 'Remise en service',
  OUT_OF_SERVICE: () => 'Mise hors service'
};

const COMMANDS = {
  team: saveTeam,
  deleteTeam,
  createDriver: async (tx, who, c) => {
    allow(who.admin);
    check(c.id == null && c.approved === true);
    return (await createDriver(tx, c)).profileId;
  },
  profile: saveProfile,
  approve: (tx, who, c) => reviewProfile(tx, who, 'approve', c),
  archiveProfile: (tx, who, c) => reviewProfile(tx, who, 'archiveProfile', c),
  deleteProfile: (tx, who, c) => reviewProfile(tx, who, 'deleteProfile', c),
  equipment: saveEquipment,
  deleteEquipment: (tx, who, c) => deleteItem(tx, who, 'equipment', c),
  slot: saveSlot,
  deleteSlot: (tx, who, c) => deleteItem(tx, who, 'slots', c),
  vehicle: async (tx, who, c) => {
    const id = await saveVehicle(tx, who, c);
    await describeVehicle(tx, id, 'vehicle');
    return id;
  },
  assign: async (tx, who, c) => {
    const id = await changeVehicle(tx, who, 'assign', c);
    await describeVehicle(tx, id, 'crew');
    return id;
  },
  createAndAssign: async (tx, who, c) => {
    const id = await changeVehicle(tx, who, 'createAndAssign', c);
    await describeVehicle(tx, id, 'crew');
    return id;
  },
  availability: async (tx, who, c) => {
    const id = await changeVehicle(tx, who, 'availability', c);
    await event(tx, id, 'availability', AVAILABILITY_EVENTS[c.status](c));
    return id;
  },
  archive: async (tx, who, c) => {
    const id = await changeVehicle(tx, who, 'archive', c);
    await event(tx, id, 'vehicle', 'Véhicule archivé');
    return id;
  },
  reserve,
  advance
};

async function execute(user, action, body) {
  const command = Object.hasOwn(COMMANDS, action) ? COMMANDS[action] : null;
  ensure(command && body && typeof body === 'object');
  if (body.id != null) integer(body.version, 0, Number.MAX_SAFE_INTEGER);
  try {
    return await inTransaction(async (tx) => command(tx, await access(tx, user, true), body));
  } catch (error) {
    if (error.name === 'SequelizeUniqueConstraintError') {
      throw ApiError.conflict('duplicate', 'Immatriculation, identifiant ou affectation déjà utilisés.');
    }
    throw error;
  }
}

/** Relevé, plein, entretien ou document du véhicule. `undoId` annule la dernière saisie. */
function recordEntry(user, e) {
  const measured = ['reading', 'fuel'].includes(e.kind);
  const service = ['oil', 'service'].includes(e.kind);
  const document = ['insurance', 'inspection'].includes(e.kind);
  ensure(measured || service || document);
  return inTransaction(async (tx) => {
    const who = await access(tx, user, true);
    const vehicle = await editable(tx, who, e.id, integer(e.version, 0, Number.MAX_SAFE_INTEGER));
    if (e.undoId != null) {
      allow(who.admin);
      const kinds = measured ? ['reading', 'fuel'] : [e.kind];
      const last = await tx.one`SELECT id, kind FROM vehicle_logbook
        WHERE ambulance_id = ${vehicle.id} AND kind = ANY(${kinds}) ORDER BY id DESC LIMIT 1`;
      check(last && last.id === recordId(e.undoId) && last.kind === e.kind);
      await tx.run`DELETE FROM vehicle_logbook WHERE id = ${last.id}`;
      await event(tx, vehicle.id, 'vehicle', 'Dernière saisie du carnet annulée');
    } else {
      const entry = measured ? await readMeasure(tx, vehicle.id, e) : readDeadline(who, e, service);
      await tx.run`INSERT INTO vehicle_logbook
        (ambulance_id, kind, odometer, fuel_level, litres, amount, due_date, due_km, reference_no, recorded_by)
        VALUES (${vehicle.id}, ${e.kind}, ${entry.odometer}, ${entry.fuelLevel}, ${entry.litres}, ${entry.amount},
                ${entry.dueDate}, ${entry.dueKm}, ${entry.referenceNo}, ${who.id})`;
    }
    await tx.run`UPDATE ambulances SET updated_at = now(), version = version + 1 WHERE id = ${vehicle.id}`;
    return vehicle.id;
  });
}

async function readMeasure(tx, vehicleId, e) {
  const fuel = e.kind === 'fuel';
  const odometer = integer(e.odometer, 0, 9_999_999);
  if (await exists(tx.one`SELECT id FROM vehicle_logbook WHERE ambulance_id = ${vehicleId} AND odometer > ${odometer} LIMIT 1`)) {
    throw ApiError.conflict('odometer', 'Kilométrage inférieur au dernier relevé.');
  }
  return {
    odometer,
    fuelLevel: fuel || e.fuelLevel != null ? integer(e.fuelLevel, 0, 100) : null,
    litres: fuel ? decimal(e.litres, 0.001, 100_000) : null,
    amount: fuel ? decimal(e.amount, 0, 10_000_000) : null
  };
}

function readDeadline(who, e, service) {
  allow(who.admin);
  const dueDate = day(e.dueDate);
  ensure(dueDate !== null || (service && e.dueKm != null));
  return {
    dueDate,
    dueKm: service && e.dueKm != null ? integer(e.dueKm, 1, 9_999_999) : null,
    referenceNo: service ? null : optionalText(e.referenceNo, 80)
  };
}

module.exports = { snapshot, missions, history, availableForPatients, execute, recordEntry };
