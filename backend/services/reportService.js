const { db, sql, inTransaction } = require('../config/database');
const { ApiError } = require('../middlewares/errorHandler');
const { Reader } = require('../utils/validation');
const { isRecordId } = require('../utils/ids');
const { ROLES, isManager, findAmbulance } = require('./crewService');

const STATUS_LABELS = { DRAFT: 'Brouillon', SUBMITTED: 'Soumis' };
const VICTIM_STATUSES = ['ALIVE', 'DECEASED_ARRIVAL', 'DECEASED_TRANSPORT'];

/** Champs saisis par l'équipe : nom JSON → colonne et règle de lecture. */
const text = (max) => (reader, key) => reader.text(key, { max });
const integer = (min, max) => (reader, key) => reader.number(key, min, max, { integer: true });
const number = (min, max) => (reader, key) => reader.number(key, min, max);
const instant = (reader, key) => reader.instant(key);
const boolean = (reader, key) => reader.boolean(key);
const FIELDS = {
  crewMembersSummary: ['crew_members_summary', text(2000)],
  patientName: ['patient_name', text(150)],
  patientAge: ['patient_age', integer(0, 130)],
  patientGender: ['patient_gender', text(20)],
  medicalHistory: ['medical_history', text(4000)],
  victimStatus: ['victim_status', (reader, key) => reader.oneOf(key, VICTIM_STATUSES)],
  consciousnessState: ['consciousness_state', text(100)],
  pupilsState: ['pupils_state', text(100)],
  painScoreEVA: ['pain_score_eva', integer(0, 10)],
  airwayStatus: ['airway_status', text(100)],
  deathConfirmedByDoctor: ['death_confirmed_by_doctor', text(150)],
  deathConfirmationTime: ['death_confirmation_time', instant],
  policeNotified: ['police_notified', boolean],
  medicoLegalObstacle: ['medico_legal_obstacle', boolean],
  bodyDestination: ['body_destination', text(150)],
  incidentType: ['incident_type', text(150)],
  emergencyLevel: ['emergency_level', text(100)],
  bloodPressure: ['blood_pressure', text(20)],
  heartRate: ['heart_rate', integer(0, 350)],
  oxygenSaturation: ['oxygen_saturation', integer(0, 100)],
  glasgowScore: ['glasgow_score', integer(3, 15)],
  bloodGlucose: ['blood_glucose', number(0, 50)],
  temperature: ['temperature', number(10, 50)],
  departureTime: ['departure_time', instant],
  arrivalPatientTime: ['arrival_patient_time', instant],
  patientPickupTime: ['patient_pickup_time', instant],
  hospitalArrivalTime: ['hospital_arrival_time', instant],
  completionTime: ['completion_time', instant],
  briefDescription: ['brief_description', text(4000)],
  observations: ['observations', text(4000)],
  actionsPerformed: ['actions_performed', text(4000)],
  medicationsAdministered: ['medications_administered', text(4000)],
  destinationHospital: ['destination_hospital', text(150)],
  receivingUnit: ['receiving_unit', text(150)],
  patientCondition: ['patient_condition', text(255)],
  outcome: ['outcome', text(255)],
  additionalComments: ['additional_comments', text(4000)]
};
// Noms de colonnes : constantes ci-dessus, jamais une valeur reçue.
const COLUMNS = Object.fromEntries(Object.values(FIELDS).map(([column]) => [column, sql([column])]));

const idText = (value) => (value === null || value === undefined ? null : String(value));

const format = (row) => ({
  id: String(row.id),
  interventionId: row.intervention_id,
  missionId: idText(row.mission_id),
  sosId: idText(row.sos_id),
  ambulanceId: String(row.ambulance_id),
  ambulanceRegistration: row.ambulance_registration,
  authorName: row.author_name ?? null,
  status: row.status,
  statusLabel: STATUS_LABELS[row.status],
  submittedAt: row.submitted_at,
  interventionDate: row.intervention_date,
  ...Object.fromEntries(Object.entries(FIELDS).map(([key, [column]]) => [key, row[column]])),
  createdAt: row.created_at,
  updatedAt: row.updated_at
});

const REPORTS = sql`SELECT r.*, u.full_name AS author_name FROM intervention_reports r
  LEFT JOIN users u ON u.id = r.author_user_id LEFT JOIN ambulance_missions m ON m.id = r.mission_id`;

/** L'hôpital lit tous les rapports ; un ambulancier, ceux qu'il a rédigés ou dont il a conduit la mission. */
const visibleTo = (user) => sql`(${isManager(user)} OR r.author_user_id = ${user.id} OR m.paramedic_user_id = ${user.id})`;

async function find(tx, user, condition) {
  const row = await tx.one`${REPORTS} WHERE ${condition} AND ${visibleTo(user)}`;
  if (!row) throw ApiError.notFound('REPORT_NOT_FOUND', 'Rapport introuvable.');
  return row;
}

async function list(user, status) {
  if (status !== undefined && !STATUS_LABELS[status]) throw new ApiError(400, 'INVALID_PARAMETER', 'Statut inconnu.');
  const rows = await db.rows`${REPORTS} WHERE ${visibleTo(user)} AND (${status ?? null}::text IS NULL OR r.status = ${status ?? null})
    ORDER BY r.created_at DESC, r.id DESC LIMIT 200`;
  return rows.map(format);
}

const get = async (user, id) => format(await find(db, user, sql`r.id = ${id}`));

/** Accepte l'identifiant de mission ou le numéro d'intervention du rapport. */
const getByMission = async (user, key) => format(await find(
  db, user, isRecordId(key) ? sql`r.mission_id = ${key}` : sql`r.intervention_id = ${String(key).slice(0, 36)}`
));

/** Missions parties qui n'ont pas encore de rapport, avec ce que le serveur sait déjà pour préremplir la fiche. */
async function missionsToReport(user) {
  const rows = await db.rows`
    SELECT m.*, a.plate_number, a.label, s.address, p.full_name AS caller_name, h.name AS hospital_name, d.full_name AS driver_name,
           (SELECT string_agg(c.first_name || ' ' || c.last_name || '|' || c.role, ';' ORDER BY c.id)
              FROM crew_members c WHERE c.assigned_ambulance_id = a.id AND c.active) AS crew
    FROM ambulance_missions m
    JOIN ambulances a ON a.id = m.ambulance_id
    JOIN sos_requests s ON s.id = m.sos_request_id
    JOIN users p ON p.id = s.patient_id
    LEFT JOIN users d ON d.id = m.paramedic_user_id
    LEFT JOIN hospitals h ON h.id = m.destination_hospital_id
    WHERE m.departed_at IS NOT NULL AND (${isManager(user)} OR m.paramedic_user_id = ${user.id})
      AND NOT EXISTS (SELECT 1 FROM intervention_reports r WHERE r.mission_id = m.id)
    ORDER BY m.id DESC LIMIT 50`;
  return rows.map((row) => {
    const crew = (row.crew ?? '').split(';').filter(Boolean).map((entry) => {
      const [name, role] = entry.split('|');
      return `${name} (${ROLES[role]})`;
    });
    return {
      missionId: String(row.id),
      sosId: String(row.sos_request_id),
      status: row.status,
      ambulanceId: String(row.ambulance_id),
      ambulanceRegistration: row.plate_number,
      ambulanceLabel: row.label,
      callerName: row.caller_name,
      address: row.address,
      destinationHospital: row.hospital_name,
      crewMembersSummary: crew.join(', ') || (row.driver_name ? `${row.driver_name} (Chauffeur)` : null),
      departureTime: row.departed_at,
      arrivalPatientTime: row.on_site_at,
      patientPickupTime: row.transporting_at,
      hospitalArrivalTime: row.arrived_at,
      completionTime: row.completed_at
    };
  });
}

function readContent(body) {
  const reader = new Reader(body);
  const values = Object.entries(FIELDS).map(([key, [column, read]]) => [COLUMNS[column], read(reader, key)]);
  const ambulanceId = reader.id('ambulanceId');
  const missionId = reader.id('missionId');
  const interventionDate = reader.instant('interventionDate') ?? new Date();
  const status = reader.oneOf('status', Object.keys(STATUS_LABELS)) ?? 'DRAFT';
  if (status === 'SUBMITTED') requireComplete(reader);
  reader.done();
  return { values, ambulanceId, missionId, interventionDate, status };
}

/** Un rapport transmis à l'hôpital est définitif : l'essentiel doit y figurer. */
function requireComplete(reader) {
  reader.text('briefDescription', { required: true, max: 4000, message: 'Décrivez l\'intervention avant de soumettre.' });
  if ((reader.body.victimStatus ?? 'ALIVE') !== 'ALIVE') {
    reader.text('deathConfirmedByDoctor', { required: true, max: 150, message: 'Indiquez le médecin ayant constaté le décès.' });
    if (!reader.body.deathConfirmationTime) reader.fail('deathConfirmationTime', 'Indiquez l\'heure du constat.');
  }
}

const join = (parts) => parts.reduce((all, part) => sql`${all}, ${part}`);

/** Le rapport s'appuie sur une mission réelle, ou à défaut sur une ambulance du parc. */
async function resolveSource(tx, user, { missionId, ambulanceId }) {
  if (missionId !== null) {
    const mission = await tx.one`SELECT m.id, m.sos_request_id, m.ambulance_id, m.departed_at, a.plate_number
      FROM ambulance_missions m JOIN ambulances a ON a.id = m.ambulance_id
      WHERE m.id = ${missionId} AND (${isManager(user)} OR m.paramedic_user_id = ${user.id})`;
    if (!mission) throw ApiError.notFound('MISSION_NOT_FOUND', 'Mission introuvable.');
    if (!mission.departed_at) throw ApiError.conflict('MISSION_NOT_STARTED', 'L\'ambulance n\'est pas encore partie.');
    if (await tx.one`SELECT id FROM intervention_reports WHERE mission_id = ${missionId}`) {
      throw ApiError.conflict('REPORT_ALREADY_EXISTS', 'Cette mission a déjà un rapport.');
    }
    return { missionId, sosId: mission.sos_request_id, ambulanceId: mission.ambulance_id, plate: mission.plate_number };
  }
  if (ambulanceId === null) throw ApiError.validation({ ambulanceId: 'Choisissez une ambulance ou une mission.' });
  const ambulance = await findAmbulance(tx, user, ambulanceId);
  return { missionId: null, sosId: null, ambulanceId: ambulance.id, plate: ambulance.plate_number };
}

function create(user, body) {
  const data = readContent(body);
  return inTransaction(async (tx) => {
    const source = await resolveSource(tx, user, data);
    const year = data.interventionDate.getUTCFullYear();
    const row = await tx.one`WITH next AS (SELECT nextval(pg_get_serial_sequence('intervention_reports', 'id')) AS id)
      INSERT INTO intervention_reports (id, intervention_id, mission_id, sos_id, ambulance_id, ambulance_registration,
        author_user_id, status, submitted_at, intervention_date, ${join(data.values.map(([column]) => column))})
      SELECT id, ${`INT-${year}-`}::text || lpad(id::text, 5, '0'), ${source.missionId}::bigint, ${source.sosId}::bigint,
        ${source.ambulanceId}::bigint, ${source.plate}, ${user.id}::bigint, ${data.status},
        CASE WHEN ${data.status === 'SUBMITTED'} THEN now() END, ${data.interventionDate}::timestamptz,
        ${join(data.values.map(([, value]) => typed(value)))} FROM next RETURNING id`;
    return format(await find(tx, user, sql`r.id = ${row.id}`));
  });
}

/** Dans un INSERT … SELECT, PostgreSQL ne déduit pas le type d'un paramètre : on le précise. */
function typed(value) {
  if (value === null) return sql`NULL`;
  if (value instanceof Date) return sql`${value}::timestamptz`;
  if (typeof value === 'boolean') return sql`${value}::boolean`;
  if (Number.isInteger(value)) return sql`${value}::int`;
  if (typeof value === 'number') return sql`${value}::float8`;
  return sql`${value}::text`;
}

async function lockDraft(tx, user, id) {
  await tx.one`SELECT id FROM intervention_reports WHERE id = ${id} FOR UPDATE`;
  const report = await find(tx, user, sql`r.id = ${id}`);
  if (report.status === 'SUBMITTED') {
    throw ApiError.conflict('REPORT_LOCKED', 'Le rapport a déjà été soumis à l\'hôpital et ne peut plus être modifié.');
  }
  return report;
}

function update(user, id, body) {
  const data = readContent(body);
  return inTransaction(async (tx) => {
    const report = await lockDraft(tx, user, id);
    const changes = join(data.values.map(([column, value]) => sql`${column} = ${typed(value)}`));
    await tx.run`UPDATE intervention_reports SET ${changes}, intervention_date = ${data.interventionDate}, status = ${data.status},
      submitted_at = CASE WHEN ${data.status === 'SUBMITTED'} THEN now() END, updated_at = now() WHERE id = ${report.id}`;
    return format(await find(tx, user, sql`r.id = ${report.id}`));
  });
}

function submit(user, id) {
  return inTransaction(async (tx) => {
    const report = await lockDraft(tx, user, id);
    const reader = new Reader(format(report));
    requireComplete(reader);
    reader.done();
    await tx.run`UPDATE intervention_reports SET status = 'SUBMITTED', submitted_at = now(), updated_at = now() WHERE id = ${report.id}`;
    return format(await find(tx, user, sql`r.id = ${report.id}`));
  });
}

function remove(user, id) {
  return inTransaction(async (tx) => {
    const report = await lockDraft(tx, user, id);
    await tx.run`DELETE FROM intervention_reports WHERE id = ${report.id}`;
  });
}

module.exports = { list, get, getByMission, missionsToReport, create, update, submit, remove };
