const { db, sql, inTransaction } = require('../config/database');
const { ApiError } = require('../middlewares/errorHandler');
const { isUuid } = require('../utils/ids');
const { pageOf } = require('../utils/pagination');

/**
 * Cycle de vie d'une demande SOS. Les transitions autorisées sont définies ici et nulle part ailleurs.
 *
 * PENDING ──► ACCEPTED ──► IN_PROGRESS ──► COMPLETED
 *    │            │  └─────────────────────►┘
 *    ├──► REJECTED └──► CANCELLED
 *    └──► CANCELLED
 */
const TRANSITIONS = {
  PENDING: ['ACCEPTED', 'REJECTED', 'CANCELLED'],
  ACCEPTED: ['IN_PROGRESS', 'COMPLETED', 'CANCELLED'],
  IN_PROGRESS: ['COMPLETED'],
  COMPLETED: [],
  REJECTED: [],
  CANCELLED: []
};
const ACTIVE = ['PENDING', 'ACCEPTED', 'IN_PROGRESS'];
const SOURCES = ['GPS', 'LAST_KNOWN', 'MANUAL'];
const CLOCK_SKEW_MS = 2 * 60 * 1000;

const notFound = () => ApiError.notFound('SOS_NOT_FOUND', 'Demande introuvable.');

function formatSos(row) {
  return {
    id: row.id,
    latitude: row.latitude,
    longitude: row.longitude,
    address: row.address,
    locationSource: row.location_source,
    locationAccuracy: row.location_accuracy,
    locationCapturedAt: row.location_captured_at,
    status: row.status,
    decisionMessage: row.decision_message,
    createdAt: row.created_at,
    updatedAt: row.updated_at
  };
}

const formatForResponder = (row) => ({ request: formatSos(row), patientId: row.patient_id, patientName: row.patient_name });

const formatHistory = (row) => ({
  id: row.id,
  sosRequestId: row.sos_request_id,
  oldStatus: row.old_status,
  newStatus: row.new_status,
  description: row.description,
  createdAt: row.created_at
});

const isNumberIn = (value, min, max) => typeof value === 'number' && value >= min && value <= max;

function validateCreation(body) {
  const fields = {};
  const { clientRequestId, locationSource, latitude, longitude, locationAccuracy, locationCapturedAt } = body;
  const address = typeof body.address === 'string' ? body.address.trim() || null : null;

  if (!isUuid(clientRequestId)) fields.clientRequestId = 'Pattern';
  if (!SOURCES.includes(locationSource)) fields.locationSource = 'NotNull';
  if (body.address != null && typeof body.address !== 'string') fields.address = 'Invalid';
  else if (address && address.length > 255) fields.address = 'Size';

  if (locationSource === 'MANUAL') {
    if (!address) fields.address ??= 'Required';
    else if (address.length < 5) fields.address = 'TooShort';
    if (latitude != null || longitude != null) fields.latitude = 'NotAllowedForManual';
  } else {
    if (latitude == null) fields.latitude = 'Required';
    else if (!isNumberIn(latitude, -90, 90)) fields.latitude = 'Invalid';
    if (longitude == null) fields.longitude = 'Required';
    else if (!isNumberIn(longitude, -180, 180)) fields.longitude = 'Invalid';
    if (locationAccuracy != null && !isNumberIn(locationAccuracy, 0, 100_000)) fields.locationAccuracy = 'Invalid';
    const capturedAt = typeof locationCapturedAt === 'string' ? Date.parse(locationCapturedAt) : NaN;
    if (locationCapturedAt == null) fields.locationCapturedAt = 'Required';
    else if (Number.isNaN(capturedAt)) fields.locationCapturedAt = 'Invalid';
    else if (capturedAt > Date.now() + CLOCK_SKEW_MS) fields.locationCapturedAt = 'InFuture';
  }
  if (Object.keys(fields).length > 0) throw ApiError.validation(fields);

  const manual = locationSource === 'MANUAL';
  return {
    clientRequestId: clientRequestId.toLowerCase(),
    locationSource,
    address,
    latitude: manual ? null : latitude,
    longitude: manual ? null : longitude,
    accuracy: manual ? null : locationAccuracy ?? null,
    capturedAt: manual ? null : new Date(locationCapturedAt)
  };
}

function addHistory(tx, requestId, oldStatus, newStatus, description, actorId) {
  return tx.run`INSERT INTO sos_history (sos_request_id, old_status, new_status, description, changed_by_user_id)
    VALUES (${requestId}, ${oldStatus}, ${newStatus}, ${description}, ${actorId})`;
}

/** Même clientRequestId déjà reçu : la demande existante est renvoyée, sans doublon. */
async function create(patientId, body) {
  const data = validateCreation(body);
  return inTransaction(async (tx) => {
    // Verrou sur le patient : deux envois simultanés ne créent jamais deux demandes actives.
    await tx.one`SELECT id FROM users WHERE id = ${patientId} FOR UPDATE`;
    const existing = await tx.one`SELECT * FROM sos_requests
      WHERE patient_id = ${patientId} AND client_request_id = ${data.clientRequestId}`;
    if (existing) return { request: formatSos(existing), created: false };

    const active = await tx.one`SELECT id FROM sos_requests WHERE patient_id = ${patientId} AND status = ANY(${ACTIVE})`;
    if (active) {
      throw ApiError.conflict('SOS_ALREADY_ACTIVE', 'Vous avez déjà une demande SOS en cours.', {
        activeRequestId: active.id
      });
    }
    const row = await tx.one`INSERT INTO sos_requests
      (patient_id, client_request_id, latitude, longitude, address, location_source, location_accuracy, location_captured_at)
      VALUES (${patientId}, ${data.clientRequestId}, ${data.latitude}, ${data.longitude}, ${data.address},
              ${data.locationSource}, ${data.accuracy}, ${data.capturedAt})
      RETURNING *`;
    await addHistory(tx, row.id, null, 'PENDING', 'Demande envoyée par le patient.', patientId);
    return { request: formatSos(row), created: true };
  });
}

/** Une demande d'un autre patient répond 404, sans révéler qu'elle existe. */
async function owned(patientId, id, tx = db, lock = sql``) {
  const row = await tx.one`SELECT * FROM sos_requests WHERE id = ${id} AND patient_id = ${patientId} ${lock}`;
  if (!row) throw notFound();
  return row;
}

async function listMine(patientId, page) {
  const { total } = await db.one`SELECT count(*) AS total FROM sos_requests WHERE patient_id = ${patientId}`;
  const items = await db.rows`SELECT * FROM sos_requests WHERE patient_id = ${patientId}
    ORDER BY created_at DESC, id DESC LIMIT ${page.size} OFFSET ${page.offset}`;
  return pageOf(items.map(formatSos), page, total);
}

const getMine = async (patientId, id) => formatSos(await owned(patientId, id));

async function statusOfMine(patientId, id) {
  const { status, decision_message: decisionMessage, updated_at: updatedAt } = await owned(patientId, id);
  return { id: Number(id), status, decisionMessage, updatedAt };
}

const historyRows = async (id) =>
  (await db.rows`SELECT * FROM sos_history WHERE sos_request_id = ${id} ORDER BY created_at, id`).map(formatHistory);

async function historyOfMine(patientId, id) {
  await owned(patientId, id);
  return historyRows(id);
}

/** Le patient ne peut annuler qu'une demande encore sans décision. */
function cancelMine(patientId, id) {
  return inTransaction(async (tx) => {
    const current = await owned(patientId, id, tx, sql`FOR UPDATE`);
    if (current.status !== 'PENDING') {
      throw ApiError.conflict(
        'INVALID_STATUS_TRANSITION',
        'Cette demande a déjà reçu une décision et ne peut plus être annulée.'
      );
    }
    const row = await tx.one`UPDATE sos_requests SET status = 'CANCELLED', updated_at = now() WHERE id = ${id} RETURNING *`;
    await addHistory(tx, id, current.status, 'CANCELLED', 'Demande annulée par le patient.', patientId);
    return formatSos(row);
  });
}

const WITH_PATIENT = sql`SELECT s.*, u.full_name AS patient_name FROM sos_requests s JOIN users u ON u.id = s.patient_id`;

function readStatuses(value) {
  const statuses = [value ?? []].flat().flatMap((entry) => String(entry).split(',')).filter(Boolean);
  if (statuses.some((status) => !TRANSITIONS[status])) {
    throw new ApiError(400, 'INVALID_PARAMETER', 'Statut inconnu.');
  }
  return statuses.length > 0 ? statuses : ACTIVE;
}

async function listForResponder(statusFilter, page) {
  const statuses = readStatuses(statusFilter);
  // File active : premier arrivé, premier traité. Demandes clôturées : les plus récentes d'abord.
  const order = statuses.some((status) => ACTIVE.includes(status))
    ? sql`s.created_at, s.id`
    : sql`s.updated_at DESC, s.id DESC`;
  const { total } = await db.one`SELECT count(*) AS total FROM sos_requests WHERE status = ANY(${statuses})`;
  const items = await db.rows`${WITH_PATIENT} WHERE s.status = ANY(${statuses})
    ORDER BY ${order} LIMIT ${page.size} OFFSET ${page.offset}`;
  return pageOf(items.map(formatForResponder), page, total);
}

async function findForResponder(id, tx = db) {
  const row = await tx.one`${WITH_PATIENT} WHERE s.id = ${id}`;
  if (!row) throw notFound();
  return formatForResponder(row);
}

async function historyForResponder(id) {
  await findForResponder(id);
  return historyRows(id);
}

async function lockStatus(tx, id) {
  const row = await tx.one`SELECT status FROM sos_requests WHERE id = ${id} FOR UPDATE`;
  if (!row) throw notFound();
  return row.status;
}

async function change(tx, actorId, id, current, target, message) {
  if (!TRANSITIONS[current].includes(target)) {
    throw ApiError.conflict('INVALID_STATUS_TRANSITION', `Transition impossible : ${current} vers ${target}.`, {
      currentStatus: current
    });
  }
  await tx.run`UPDATE sos_requests
    SET status = ${target}, decision_message = COALESCE(${message}, decision_message), updated_at = now() WHERE id = ${id}`;
  await addHistory(tx, id, current, target, message ?? 'Statut mis à jour par les secours.', actorId);
}

function decide(actorId, id, body) {
  const message = typeof body.message === 'string' ? body.message.trim() || null : null;
  const fields = {};
  if (!TRANSITIONS[body.status]) fields.status = 'NotNull';
  if (body.message != null && typeof body.message !== 'string') fields.message = 'Invalid';
  else if (message && message.length > 500) fields.message = 'Size';
  else if (body.status === 'REJECTED' && !message) fields.message = 'RequiredForRejection';
  if (Object.keys(fields).length > 0) throw ApiError.validation(fields);

  return inTransaction(async (tx) => {
    const current = await lockStatus(tx, id);
    const mission = await tx.one`SELECT id FROM ambulance_missions
      WHERE sos_request_id = ${id} AND status NOT IN ('COMPLETED', 'CANCELLED')`;
    if (mission) throw ApiError.conflict('mission_active', 'Utilisez la mission active dans la flotte.');
    await change(tx, actorId, id, current, body.status, message);
    return findForResponder(id, tx);
  });
}

/** Répercute l'avancement d'une mission (E3) sur la demande, dans la transaction de la flotte. */
async function followMission(tx, actorId, id, target, message) {
  const current = await lockStatus(tx, id);
  // Départ de l'ambulance après un démarrage manuel : ne pas doubler l'événement.
  if (target === 'IN_PROGRESS' && current === 'IN_PROGRESS') return;
  if (target !== 'ACCEPTED') return change(tx, actorId, id, current, target, message);
  if (current !== 'IN_PROGRESS') return;
  await tx.run`UPDATE sos_requests
    SET status = 'ACCEPTED', decision_message = 'Nouvelle affectation attendue.', updated_at = now() WHERE id = ${id}`;
  await addHistory(tx, id, current, 'ACCEPTED', 'Mission annulée, nouvelle affectation attendue.', actorId);
}

module.exports = {
  create,
  listMine,
  getMine,
  statusOfMine,
  historyOfMine,
  cancelMine,
  listForResponder,
  findForResponder,
  historyForResponder,
  decide,
  followMission
};
