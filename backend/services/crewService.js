const { db, sql, inTransaction } = require('../config/database');
const { ApiError } = require('../middlewares/errorHandler');
const { Reader } = require('../utils/validation');
const { isRecordId } = require('../utils/ids');

const ROLES = { CHAUFFEUR: 'Chauffeur', AMBULANCIER: 'Ambulancier', INFIRMIER: 'Infirmier', MEDECIN: 'Médecin' };
const PHONE_RE = /^\+?[\d ().-]{6,30}$/;
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const idText = (value) => (value === null ? null : String(value));
const isManager = (user) => user.role !== 'PARAMEDIC';

const MEMBERS = sql`SELECT m.*, a.plate_number FROM crew_members m LEFT JOIN ambulances a ON a.id = m.assigned_ambulance_id`;
const ORDER = sql`ORDER BY m.last_name, m.first_name, m.id`;

const format = (row) => ({
  id: String(row.id),
  firstName: row.first_name,
  lastName: row.last_name,
  role: row.role,
  roleLabel: ROLES[row.role],
  phone: row.phone,
  email: row.email,
  qualification: row.qualification,
  active: row.active,
  assignedAmbulanceId: idText(row.assigned_ambulance_id),
  assignedAmbulanceRegistration: row.plate_number ?? null
});

function assertManager(user) {
  if (!isManager(user)) throw ApiError.forbidden('FORBIDDEN', 'Seul l\'hôpital gère les membres d\'équipage.');
}

/** Ambulances du parc (E3). Un ambulancier n'accède qu'à celle qu'il conduit. */
async function findAmbulance(tx, user, id) {
  const row = await tx.one`SELECT id, plate_number, label, paramedic_user_id FROM ambulances WHERE id = ${id} AND NOT archived`;
  if (!row || (!isManager(user) && row.paramedic_user_id !== user.id)) {
    throw ApiError.notFound('AMBULANCE_NOT_FOUND', 'Ambulance introuvable.');
  }
  return row;
}

async function findMember(tx, id) {
  const row = await tx.one`${MEMBERS} WHERE m.id = ${id} AND m.active`;
  if (!row) throw ApiError.notFound('CREW_MEMBER_NOT_FOUND', 'Membre d\'équipage introuvable.');
  return row;
}

const list = async () => (await db.rows`${MEMBERS} WHERE m.active ${ORDER}`).map(format);
const listUnassigned = async () =>
  (await db.rows`${MEMBERS} WHERE m.active AND m.assigned_ambulance_id IS NULL ${ORDER}`).map(format);
const get = async (id) => format(await findMember(db, id));

function read(body) {
  const reader = new Reader(body);
  const data = {
    firstName: reader.text('firstName', { required: true, max: 100 }),
    lastName: reader.text('lastName', { required: true, max: 100 }),
    role: reader.oneOf('role', Object.keys(ROLES), { required: true }),
    phone: reader.text('phone', { max: 30 }),
    email: reader.text('email', { max: 190 }),
    qualification: reader.text('qualification', { max: 150 }),
    ambulanceId: reader.id('assignedAmbulanceId')
  };
  if (data.phone && !PHONE_RE.test(data.phone)) reader.fail('phone', 'Numéro de téléphone invalide.');
  if (data.email && !EMAIL_RE.test(data.email)) reader.fail('email', 'Adresse e-mail invalide.');
  reader.done();
  return data;
}

function save(user, id, body) {
  assertManager(user);
  const data = read(body);
  return inTransaction(async (tx) => {
    if (data.ambulanceId !== null) await findAmbulance(tx, user, data.ambulanceId);
    if (id !== null) await findMember(tx, id);
    const saved = id === null
      ? await tx.one`INSERT INTO crew_members (first_name, last_name, role, phone, email, qualification, assigned_ambulance_id)
          VALUES (${data.firstName}, ${data.lastName}, ${data.role}, ${data.phone}, ${data.email}, ${data.qualification},
                  ${data.ambulanceId}) RETURNING id`
      : await tx.one`UPDATE crew_members SET first_name = ${data.firstName}, last_name = ${data.lastName}, role = ${data.role},
          phone = ${data.phone}, email = ${data.email}, qualification = ${data.qualification},
          assigned_ambulance_id = ${data.ambulanceId}, updated_at = now() WHERE id = ${id} RETURNING id`;
    return format(await findMember(tx, saved.id));
  });
}

/** Le membre est désactivé, pas effacé : les rapports passés gardent leur équipe. */
async function remove(user, id) {
  assertManager(user);
  await findMember(db, id);
  await db.run`UPDATE crew_members SET active = FALSE, assigned_ambulance_id = NULL, updated_at = now() WHERE id = ${id}`;
}

async function crewOf(tx, user, ambulanceId) {
  const ambulance = await findAmbulance(tx, user, ambulanceId);
  const members = (await tx.rows`${MEMBERS} WHERE m.active AND m.assigned_ambulance_id = ${ambulance.id} ${ORDER}`).map(format);
  const roles = [...new Set(members.map((member) => member.roleLabel))];
  return {
    ambulanceId: String(ambulance.id),
    ambulanceRegistration: ambulance.plate_number,
    ambulanceLabel: ambulance.label,
    hasAssignedTeam: members.length > 0,
    teamCount: members.length,
    compositionSummary: roles.join(' + ') || 'Aucune équipe assignée',
    members
  };
}

const getCrew = (user, ambulanceId) => crewOf(db, user, ambulanceId);

/** Ambulances sur lesquelles l'utilisateur compose une équipe. */
const listAmbulances = async (user) => (await db.rows`
  SELECT a.id, a.plate_number, a.label, a.vehicle_type, a.status,
         (SELECT count(*) FROM crew_members m WHERE m.assigned_ambulance_id = a.id AND m.active) AS team_count
  FROM ambulances a WHERE NOT a.archived AND (${isManager(user)} OR a.paramedic_user_id = ${user.id}) ORDER BY a.label, a.id`
).map((row) => ({
  id: String(row.id),
  registration: row.plate_number,
  label: row.label,
  vehicleType: row.vehicle_type,
  status: row.status,
  teamCount: row.team_count
}));

/** Remplace toute l'équipe de l'ambulance par les membres choisis. */
function assignCrew(user, ambulanceId, body) {
  const ids = Array.isArray(body?.memberIds) ? [...new Set(body.memberIds.map(String))] : null;
  if (!ids || ids.length > 10 || !ids.every(isRecordId)) {
    throw ApiError.validation({ memberIds: 'Liste de 10 membres maximum attendue.' });
  }
  return inTransaction(async (tx) => {
    const ambulance = await findAmbulance(tx, user, ambulanceId);
    const members = await tx.rows`SELECT id, assigned_ambulance_id FROM crew_members
      WHERE id = ANY(${ids}::bigint[]) AND active ORDER BY id FOR UPDATE`;
    if (members.length !== ids.length) throw ApiError.notFound('CREW_MEMBER_NOT_FOUND', 'Membre d\'équipage introuvable.');
    if (members.some((member) => member.assigned_ambulance_id !== null && member.assigned_ambulance_id !== ambulance.id)) {
      throw ApiError.conflict('MEMBER_ALREADY_ASSIGNED', 'Un membre choisi est déjà affecté à une autre ambulance.');
    }
    await tx.run`UPDATE crew_members SET assigned_ambulance_id = NULL, updated_at = now()
      WHERE assigned_ambulance_id = ${ambulance.id} AND id <> ALL(${ids}::bigint[])`;
    await tx.run`UPDATE crew_members SET assigned_ambulance_id = ${ambulance.id}, updated_at = now() WHERE id = ANY(${ids}::bigint[])`;
    return crewOf(tx, user, ambulance.id);
  });
}

async function removeFromAmbulance(user, ambulanceId, memberId) {
  const ambulance = await findAmbulance(db, user, ambulanceId);
  await db.run`UPDATE crew_members SET assigned_ambulance_id = NULL, updated_at = now()
    WHERE id = ${memberId} AND assigned_ambulance_id = ${ambulance.id}`;
}

module.exports = {
  ROLES, isManager, findAmbulance, list, listUnassigned, get, save, remove, getCrew, listAmbulances, assignCrew, removeFromAmbulance
};
