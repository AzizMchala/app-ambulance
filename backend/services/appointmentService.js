const crypto = require('crypto');
const { db, sql, inTransaction } = require('../config/database');
const { ApiError } = require('../middlewares/errorHandler');
const { isRecordId } = require('../utils/ids');
const { readPage, pageOf } = require('../utils/pagination');
const { Reader, isDay } = require('../utils/validation');
const { longDay, notify, scheduleReminders, cancelReminders } = require('./notificationService');

const STATUSES = ['PENDING', 'CONFIRMED', 'REJECTED', 'CANCELLED', 'COMPLETED'];
const HOLDS_SLOT = sql`status IN ('PENDING', 'CONFIRMED')`;
/** Décisions de l'hôpital selon le statut actuel. */
const DECISIONS = { PENDING: ['CONFIRMED', 'REJECTED'], CONFIRMED: ['COMPLETED'] };
const TIME_RE = /^([01]\d|2[0-3]):[0-5]\d$/;

const appointmentNotFound = () => ApiError.notFound('APPOINTMENT_NOT_FOUND', 'Rendez-vous introuvable.');
const slotTaken = () => ApiError.conflict(
  'APPOINTMENT_SLOT_TAKEN',
  'Désolé, ce créneau horaire n\'est plus disponible. Veuillez en sélectionner un autre.'
);

const formatAppointment = (row) => ({
  id: row.id,
  hospitalId: row.hospital_id,
  hospitalName: row.hospital_name,
  department: row.department,
  appointmentDate: row.appointment_date,
  timeSlot: row.time_slot,
  reason: row.reason,
  additionalInfo: row.additional_info,
  status: row.status,
  decisionMessage: row.decision_message,
  qrToken: row.qr_token,
  checkedIn: row.checked_in,
  checkedInAt: row.checked_in_at,
  createdAt: row.created_at,
  updatedAt: row.updated_at
});

/** Vue de l'hôpital : le nom du patient, jamais son pass QR (il doit être présenté par le patient). */
const formatForHospital = (row) => ({ ...formatAppointment(row), qrToken: null, patientName: row.patient_name });

const formatPass = (row) => ({
  id: row.id,
  patientName: row.patient_name,
  hospitalId: row.hospital_id,
  hospitalName: row.hospital_name,
  department: row.department,
  appointmentDate: row.appointment_date,
  timeSlot: row.time_slot,
  reason: row.reason,
  status: row.status,
  checkedIn: row.checked_in,
  checkedInAt: row.checked_in_at
});

const formatModification = (row) => ({
  id: row.id,
  appointmentId: row.appointment_id,
  patientId: row.patient_id,
  patientName: row.patient_name,
  hospitalId: row.hospital_id,
  hospitalName: row.hospital_name,
  oldDate: row.old_date,
  oldTimeSlot: row.old_time_slot,
  oldReason: row.old_reason,
  newDate: row.new_date,
  newTimeSlot: row.new_time_slot,
  newReason: row.new_reason,
  patientMessage: row.patient_message,
  status: row.status,
  hospitalResponse: row.hospital_response,
  createdAt: row.created_at,
  reviewedAt: row.reviewed_at
});

const formatHospital = (row) => ({
  id: row.id,
  name: row.name,
  address: row.address,
  city: row.city,
  phone: row.phone,
  department: row.department,
  availableDays: row.available_days.split(',').map(Number),
  workingHoursStart: row.working_hours_start,
  workingHoursEnd: row.working_hours_end,
  slotDurationMinutes: row.slot_duration_minutes
});

const formatBlockedSlot = (row) => ({
  id: row.id,
  hospitalId: row.hospital_id,
  department: row.department,
  blockedDate: row.blocked_date,
  timeSlot: row.time_slot,
  reason: row.reason,
  createdAt: row.created_at
});

// ---------------------------------------------------------------- Établissements et créneaux

const toMinutes = (time) => Number(time.slice(0, 2)) * 60 + Number(time.slice(3, 5));
const toTime = (minutes) => `${String(Math.floor(minutes / 60)).padStart(2, '0')}:${String(minutes % 60).padStart(2, '0')}`;

/** Date et heure à Tunis, où se trouvent les établissements. */
function tunisNow() {
  const [date, time] = new Intl.DateTimeFormat('sv-SE', {
    timeZone: 'Africa/Tunis', dateStyle: 'short', timeStyle: 'short'
  }).format(new Date()).split(' ');
  return { date, time };
}

function daySlots(hospital, date) {
  const weekday = new Date(`${date}T00:00:00Z`).getUTCDay() || 7;
  if (!hospital.available_days.split(',').includes(String(weekday))) return [];
  const slots = [];
  const end = toMinutes(hospital.working_hours_end);
  const step = hospital.slot_duration_minutes;
  for (let start = toMinutes(hospital.working_hours_start); start + step <= end; start += step) {
    slots.push(`${toTime(start)} - ${toTime(start + step)}`);
  }
  return slots;
}

async function findHospital(tx, id) {
  const hospital = await tx.one`SELECT * FROM hospitals WHERE id = ${id} AND is_active`;
  if (!hospital) throw ApiError.notFound('HOSPITAL_NOT_FOUND', 'Hôpital introuvable.');
  return hospital;
}

const listHospitals = async () =>
  (await db.rows`SELECT * FROM hospitals WHERE is_active ORDER BY name, id`).map(formatHospital);

/** Créneaux du jour. `ignore` : le rendez-vous et la demande qu'on est justement en train de déplacer. */
async function slotsOf(tx, hospital, department, date, ignore = {}) {
  const inDepartment = sql`(${department}::text IS NULL OR lower(department) = lower(${department}))`;
  const taken = await tx.rows`
    SELECT time_slot FROM appointments
    WHERE hospital_id = ${hospital.id} AND appointment_date = ${date} AND ${HOLDS_SLOT} AND ${inDepartment}
      AND id <> ${ignore.appointmentId ?? 0}
    UNION ALL
    SELECT m.new_time_slot FROM appointment_modification_requests m JOIN appointments a ON a.id = m.appointment_id
    WHERE m.hospital_id = ${hospital.id} AND m.new_date = ${date} AND m.status = 'PENDING' AND m.id <> ${ignore.modificationId ?? 0}
      AND (${department}::text IS NULL OR lower(a.department) = lower(${department}))
    UNION ALL
    SELECT time_slot FROM hospital_blocked_slots
    WHERE hospital_id = ${hospital.id} AND blocked_date = ${date} AND (department IS NULL OR ${inDepartment})`;
  const occupied = new Set(taken.map((row) => row.time_slot));
  const now = tunisNow();
  return daySlots(hospital, date).map((slot) => ({
    slot,
    // Un blocage sans heure (null) ferme toute la journée.
    isAvailable: !occupied.has(null) && !occupied.has(slot)
      && (date > now.date || (date === now.date && slot.slice(0, 5) > now.time))
  }));
}

async function listSlots(hospitalId, query) {
  if (!isDay(query.date)) throw new ApiError(400, 'INVALID_PARAMETER', 'Date attendue : AAAA-MM-JJ.');
  const department = typeof query.department === 'string' ? query.department.trim() || null : null;
  return slotsOf(db, await findHospital(db, hospitalId), department, query.date);
}

/** Réservations d'un même établissement traitées une par une : un créneau n'est attribué qu'une fois. */
const lockHospital = (tx, hospitalId) => tx.one`SELECT pg_advisory_xact_lock(4, ${hospitalId}::int)`;

async function assertSlotFree(tx, hospital, department, date, slot, ignore) {
  const slots = await slotsOf(tx, hospital, department, date, ignore);
  if (!slots.find((item) => item.slot === slot)?.isAvailable) throw slotTaken();
}

// ---------------------------------------------------------------- Patient

function readAppointment(body) {
  const reader = new Reader(body);
  const data = {
    hospitalId: reader.id('hospitalId', { required: true }),
    department: reader.text('department', { required: true, max: 100 }),
    date: reader.day('appointmentDate', { required: true }),
    slot: reader.text('timeSlot', { required: true, max: 30 }),
    reason: reader.text('reason', { required: true, min: 5, max: 500, message: 'Le motif doit contenir au moins 5 caractères.' }),
    additionalInfo: reader.text('additionalInfo', { max: 2000 })
  };
  if (data.date && data.date < tunisNow().date) {
    reader.fail('appointmentDate', 'La date doit être aujourd\'hui ou dans le futur.');
  }
  reader.done();
  return data;
}

async function owned(tx, patientId, id, lock = sql``) {
  const row = await tx.one`SELECT * FROM appointments WHERE id = ${id} AND patient_id = ${patientId} ${lock}`;
  if (!row) throw appointmentNotFound();
  return row;
}

const getMine = async (patientId, id) => formatAppointment(await owned(db, patientId, id));

function create(patientId, body) {
  const data = readAppointment(body);
  return inTransaction(async (tx) => {
    await lockHospital(tx, data.hospitalId);
    const hospital = await findHospital(tx, data.hospitalId);
    await assertSlotFree(tx, hospital, data.department, data.date, data.slot);
    const row = await tx.one`INSERT INTO appointments
      (patient_id, hospital_id, hospital_name, department, appointment_date, time_slot, reason, additional_info)
      VALUES (${patientId}, ${hospital.id}, ${hospital.name}, ${data.department}, ${data.date}, ${data.slot},
              ${data.reason}, ${data.additionalInfo}) RETURNING *`;
    return formatAppointment(row);
  });
}

function update(patientId, id, body) {
  const data = readAppointment(body);
  return inTransaction(async (tx) => {
    await lockHospital(tx, data.hospitalId);
    const current = await owned(tx, patientId, id, sql`FOR UPDATE`);
    if (current.status !== 'PENDING') {
      throw ApiError.conflict('INVALID_STATUS_TRANSITION', 'Ce rendez-vous ne peut plus être modifié.');
    }
    const hospital = await findHospital(tx, data.hospitalId);
    await assertSlotFree(tx, hospital, data.department, data.date, data.slot, { appointmentId: current.id });
    const row = await tx.one`UPDATE appointments SET hospital_id = ${hospital.id}, hospital_name = ${hospital.name},
      department = ${data.department}, appointment_date = ${data.date}, time_slot = ${data.slot}, reason = ${data.reason},
      additional_info = ${data.additionalInfo}, updated_at = now() WHERE id = ${current.id} RETURNING *`;
    return formatAppointment(row);
  });
}

function cancel(patientId, id) {
  return inTransaction(async (tx) => {
    const current = await owned(tx, patientId, id, sql`FOR UPDATE`);
    if (!['PENDING', 'CONFIRMED'].includes(current.status) || current.checked_in) {
      throw ApiError.conflict('INVALID_STATUS_TRANSITION', 'Ce rendez-vous ne peut plus être annulé.');
    }
    const row = await tx.one`UPDATE appointments SET status = 'CANCELLED', updated_at = now() WHERE id = ${current.id} RETURNING *`;
    await tx.run`UPDATE appointment_modification_requests SET status = 'CANCELLED', reviewed_at = now()
      WHERE appointment_id = ${current.id} AND status = 'PENDING'`;
    await cancelReminders(tx, current.id);
    return formatAppointment(row);
  });
}

// ---------------------------------------------------------------- Recherche

const SORTS = {
  createdAt: sql`a.created_at`,
  updatedAt: sql`a.updated_at`,
  appointmentDate: sql`a.appointment_date`,
  hospitalName: sql`a.hospital_name`,
  status: sql`a.status`
};
const like = (value) => `%${value.replace(/[\\%_]/g, '\\$&')}%`;
const queryText = (value) => (typeof value === 'string' && value.trim() ? value.trim().slice(0, 200) : null);

function readFilters(query) {
  const badDay = ['date', 'startDate', 'endDate'].some((key) => query[key] !== undefined && !isDay(query[key]));
  const badHospital = query.hospitalId !== undefined && !isRecordId(query.hospitalId);
  const badStatus = query.status !== undefined && !STATUSES.includes(query.status);
  if (badDay || badHospital || badStatus) throw new ApiError(400, 'INVALID_PARAMETER', 'Filtre invalide.');

  const conditions = [sql`TRUE`];
  const search = queryText(query.search);
  const department = queryText(query.department);
  const patientName = queryText(query.patientName);
  const timeSlot = queryText(query.timeSlot);
  if (search) {
    conditions.push(sql`(a.hospital_name ILIKE ${like(search)} OR a.department ILIKE ${like(search)}
      OR a.reason ILIKE ${like(search)} OR u.full_name ILIKE ${like(search)})`);
  }
  if (patientName) conditions.push(sql`u.full_name ILIKE ${like(patientName)}`);
  if (department) conditions.push(sql`a.department ILIKE ${like(department)}`);
  if (timeSlot) conditions.push(sql`a.time_slot = ${timeSlot}`);
  if (query.hospitalId) conditions.push(sql`a.hospital_id = ${query.hospitalId}`);
  if (query.status) conditions.push(sql`a.status = ${query.status}`);
  if (query.date) conditions.push(sql`a.appointment_date = ${query.date}`);
  if (query.startDate) conditions.push(sql`a.appointment_date >= ${query.startDate}`);
  if (query.endDate) conditions.push(sql`a.appointment_date <= ${query.endDate}`);
  return conditions.reduce((all, condition) => sql`${all} AND ${condition}`);
}

async function search(query, scope, format) {
  const page = readPage(query);
  const where = sql`${scope} AND ${readFilters(query)}`;
  const column = Object.hasOwn(SORTS, query.sortBy ?? '') ? SORTS[query.sortBy] : SORTS.createdAt;
  const direction = String(query.sortOrder).toUpperCase() === 'ASC' ? sql`ASC` : sql`DESC`;
  const from = sql`FROM appointments a JOIN users u ON u.id = a.patient_id WHERE ${where}`;
  const { total } = await db.one`SELECT count(*) AS total ${from}`;
  const items = await db.rows`SELECT a.*, u.full_name AS patient_name ${from}
    ORDER BY ${column} ${direction}, a.time_slot ${direction}, a.id ${direction} LIMIT ${page.size} OFFSET ${page.offset}`;
  return pageOf(items.map(format), page, total);
}

const searchMine = (patientId, query) => search(query, sql`a.patient_id = ${patientId}`, formatAppointment);
const searchAll = (query) => search(query, sql`TRUE`, formatForHospital);

// ---------------------------------------------------------------- Hôpital

const withPatient = (tx, condition, lock = sql``) => tx.one`
  SELECT a.*, u.full_name AS patient_name FROM appointments a JOIN users u ON u.id = a.patient_id WHERE ${condition} ${lock}`;

function decide(id, body) {
  const reader = new Reader(body);
  const target = reader.oneOf('status', STATUSES, { required: true });
  const message = reader.text('message', { max: 500 });
  reader.done();
  return inTransaction(async (tx) => {
    const current = await withPatient(tx, sql`a.id = ${id}`, sql`FOR UPDATE OF a`);
    if (!current) throw appointmentNotFound();
    if (!DECISIONS[current.status]?.includes(target)) {
      throw ApiError.conflict('INVALID_STATUS_TRANSITION', 'Ce rendez-vous a déjà reçu une décision.', { currentStatus: current.status });
    }
    const confirmed = target === 'CONFIRMED';
    await tx.run`UPDATE appointments SET status = ${target}, decision_message = COALESCE(${message}, decision_message),
      qr_token = COALESCE(${confirmed ? newPassToken() : null}, qr_token),
      qr_token_created_at = ${confirmed ? new Date() : current.qr_token_created_at}, updated_at = now() WHERE id = ${current.id}`;
    const when = `le ${longDay(current.appointment_date)} de ${current.time_slot.replace(' - ', ' à ')}`;
    if (confirmed) {
      await notify(tx, current, 'ACCEPTED', 'Rendez-vous confirmé', `${current.hospital_name} vous attend ${when}.`);
      await scheduleReminders(tx, current.id);
    } else if (target === 'REJECTED') {
      await notify(tx, current, 'REJECTED', 'Rendez-vous refusé',
        `${current.hospital_name} n'a pas pu retenir votre demande pour ${when}.${message ? ` Motif : ${message}` : ''}`);
    }
    return formatForHospital(await withPatient(tx, sql`a.id = ${current.id}`));
  });
}

const newPassToken = () => `PASS-${crypto.randomUUID().replaceAll('-', '').toUpperCase()}`;

function assertHospital(row, staffHospitalId) {
  if (staffHospitalId !== undefined && String(row.hospital_id) !== String(staffHospitalId)) {
    throw ApiError.forbidden('WRONG_HOSPITAL', 'Ce rendez-vous n\'appartient pas à votre établissement.');
  }
}

const PASS_REFUSALS = {
  REJECTED: ['APPOINTMENT_REJECTED', 'Ce rendez-vous a été refusé.'],
  CANCELLED: ['APPOINTMENT_CANCELLED', 'Ce rendez-vous a été annulé.'],
  PENDING: ['APPOINTMENT_PENDING', 'Ce rendez-vous n\'a pas encore été confirmé par l\'hôpital.']
};

async function verifyPass(token, staffHospitalId) {
  const clean = typeof token === 'string' ? token.trim() : '';
  const row = clean ? await withPatient(db, sql`a.qr_token = ${clean}`) : null;
  if (!row) throw ApiError.notFound('INVALID_QR_TOKEN', 'Ce QR Code n\'est pas valide ou n\'existe pas.');
  const refusal = PASS_REFUSALS[row.status];
  if (refusal) throw new ApiError(400, ...refusal);
  assertHospital(row, staffHospitalId);
  return formatPass(row);
}

function checkIn(staffId, id, staffHospitalId) {
  return inTransaction(async (tx) => {
    const row = await withPatient(tx, sql`a.id = ${id}`, sql`FOR UPDATE OF a`);
    if (!row) throw appointmentNotFound();
    assertHospital(row, staffHospitalId);
    if (row.checked_in) {
      throw ApiError.conflict('ALREADY_CHECKED_IN', 'Ce rendez-vous a déjà fait l\'objet d\'un enregistrement d\'arrivée.');
    }
    if (row.status !== 'CONFIRMED') {
      throw new ApiError(400, 'INVALID_STATUS', 'Seuls les rendez-vous confirmés peuvent faire l\'objet d\'un check-in.');
    }
    await tx.run`UPDATE appointments SET checked_in = TRUE, checked_in_at = now(), checked_in_by_user_id = ${staffId},
      updated_at = now() WHERE id = ${row.id}`;
    await cancelReminders(tx, row.id);
    return formatPass(await withPatient(tx, sql`a.id = ${row.id}`));
  });
}

async function statistics(query) {
  const year = query.year === undefined ? Number(tunisNow().date.slice(0, 4)) : Number(query.year);
  const hospitalId = query.hospitalId ?? null;
  if (!Number.isInteger(year) || year < 2000 || year > 2100 || (hospitalId !== null && !isRecordId(hospitalId))) {
    throw new ApiError(400, 'INVALID_PARAMETER', 'Année ou établissement invalide.');
  }
  const rows = await db.rows`
    SELECT month::int AS month, status, count(*) AS count FROM (
      SELECT extract(month FROM created_at AT TIME ZONE 'Africa/Tunis') AS month, status FROM appointments
      WHERE extract(year FROM created_at AT TIME ZONE 'Africa/Tunis') = ${year}
        AND (${hospitalId}::bigint IS NULL OR hospital_id = ${hospitalId}::bigint)
    ) requests GROUP BY month, status`;
  const sum = (condition) => rows.filter(condition).reduce((total, row) => total + row.count, 0);
  const monthlyBreakdown = Array.from({ length: 12 }, (_, i) => ({ month: i + 1, count: sum((row) => row.month === i + 1) }));
  const total = sum(() => true);
  const of = (status) => sum((row) => row.status === status);
  return {
    totalAppointments: total,
    confirmedAppointments: of('CONFIRMED'),
    pendingAppointments: of('PENDING'),
    cancelledAppointments: of('CANCELLED'),
    rejectedAppointments: of('REJECTED'),
    completedAppointments: of('COMPLETED'),
    selectedYear: year,
    peakMonth: monthlyBreakdown.reduce((peak, item) => (item.count > peak.count ? item : peak)).month,
    monthlyAverage: Math.round((total / 12) * 100) / 100,
    monthlyBreakdown
  };
}

async function updateSchedule(hospitalId, body) {
  const reader = new Reader(body);
  const start = reader.text('workingHoursStart', { required: true, max: 5 });
  const end = reader.text('workingHoursEnd', { required: true, max: 5 });
  const duration = reader.number('slotDurationMinutes', 5, 240, { integer: true }) ?? 30;
  const days = [...new Set((reader.text('availableDays', { required: true, max: 50 }) ?? '').split(',').map((day) => day.trim()))].sort();
  if (start && !TIME_RE.test(start)) reader.fail('workingHoursStart', 'Heure attendue : HH:MM.');
  if (end && !TIME_RE.test(end)) reader.fail('workingHoursEnd', 'Heure attendue : HH:MM.');
  else if (start && end && start >= end) reader.fail('workingHoursEnd', 'La fermeture doit suivre l\'ouverture.');
  if (!days.every((day) => /^[1-7]$/.test(day))) reader.fail('availableDays', 'Jours attendus : 1 (lundi) à 7 (dimanche).');
  reader.done();
  const row = await db.one`UPDATE hospitals SET working_hours_start = ${start}, working_hours_end = ${end},
    slot_duration_minutes = ${duration}, available_days = ${days.join(',')}, updated_at = now()
    WHERE id = ${hospitalId} AND is_active RETURNING *`;
  if (!row) throw ApiError.notFound('HOSPITAL_NOT_FOUND', 'Hôpital introuvable.');
  return formatHospital(row);
}

async function blockSlot(body) {
  const reader = new Reader(body);
  const hospitalId = reader.id('hospitalId', { required: true });
  const department = reader.text('department', { max: 100 });
  const date = reader.day('blockedDate', { required: true });
  const slot = reader.text('timeSlot', { max: 30 });
  const reason = reader.text('reason', { max: 255 });
  reader.done();
  await findHospital(db, hospitalId);
  return formatBlockedSlot(await db.one`INSERT INTO hospital_blocked_slots (hospital_id, department, blocked_date, time_slot, reason)
    VALUES (${hospitalId}, ${department}, ${date}, ${slot}, ${reason}) RETURNING *`);
}

const listBlockedSlots = async (hospitalId) => (await db.rows`SELECT * FROM hospital_blocked_slots
  WHERE hospital_id = ${hospitalId} ORDER BY blocked_date, time_slot NULLS FIRST, id`).map(formatBlockedSlot);

const unblockSlot = (id) => db.run`DELETE FROM hospital_blocked_slots WHERE id = ${id}`;

// ---------------------------------------------------------------- Demandes de modification

function requestModification(patientId, appointmentId, body) {
  const reader = new Reader(body);
  const date = reader.day('newDate', { required: true });
  const slot = reader.text('newTimeSlot', { required: true, max: 30 });
  const reason = reader.text('newReason', { required: true, min: 5, max: 500, message: 'Le motif doit contenir au moins 5 caractères.' });
  const message = reader.text('patientMessage', { max: 500 });
  if (date && date < tunisNow().date) reader.fail('newDate', 'La date doit être aujourd\'hui ou dans le futur.');
  reader.done();
  return inTransaction(async (tx) => {
    await lockHospital(tx, (await owned(tx, patientId, appointmentId)).hospital_id);
    const current = await owned(tx, patientId, appointmentId, sql`FOR UPDATE`);
    if (!['PENDING', 'CONFIRMED'].includes(current.status) || current.checked_in) {
      throw ApiError.conflict('INVALID_STATUS_TRANSITION', 'Ce rendez-vous ne peut pas faire l\'objet d\'une demande de modification.');
    }
    if (await tx.one`SELECT id FROM appointment_modification_requests WHERE appointment_id = ${current.id} AND status = 'PENDING'`) {
      throw ApiError.conflict('MODIFICATION_ALREADY_PENDING', 'Une demande de modification est déjà en attente d\'approbation pour ce rendez-vous.');
    }
    await assertSlotFree(tx, await findHospital(tx, current.hospital_id), current.department, date, slot, { appointmentId: current.id });
    return formatModification(await tx.one`INSERT INTO appointment_modification_requests
      (appointment_id, patient_id, hospital_id, hospital_name, old_date, old_time_slot, old_reason,
       new_date, new_time_slot, new_reason, patient_message)
      VALUES (${current.id}, ${patientId}, ${current.hospital_id}, ${current.hospital_name}, ${current.appointment_date},
              ${current.time_slot}, ${current.reason}, ${date}, ${slot}, ${reason}, ${message}) RETURNING *`);
  });
}

async function pageOfModifications(query, scope, order) {
  const page = readPage(query);
  const { total } = await db.one`SELECT count(*) AS total FROM appointment_modification_requests m WHERE ${scope}`;
  const items = await db.rows`SELECT m.*, u.full_name AS patient_name FROM appointment_modification_requests m
    JOIN users u ON u.id = m.patient_id WHERE ${scope} ORDER BY ${order} LIMIT ${page.size} OFFSET ${page.offset}`;
  return pageOf(items.map(formatModification), page, total);
}

const listMyModifications = (patientId, query) =>
  pageOfModifications(query, sql`m.patient_id = ${patientId}`, sql`m.created_at DESC, m.id DESC`);

function listPendingModifications(query) {
  const hospitalId = query.hospitalId ?? null;
  if (hospitalId !== null && !isRecordId(hospitalId)) throw new ApiError(400, 'INVALID_PARAMETER', 'Établissement invalide.');
  return pageOfModifications(
    query,
    sql`m.status = 'PENDING' AND (${hospitalId}::bigint IS NULL OR m.hospital_id = ${hospitalId}::bigint)`,
    sql`m.created_at, m.id`
  );
}

function reviewModification(id, body) {
  const reader = new Reader(body);
  const approved = reader.boolean('approved', { required: true });
  const response = reader.text('hospitalResponse', { max: 500 });
  reader.done();
  return inTransaction(async (tx) => {
    const found = await tx.one`SELECT hospital_id FROM appointment_modification_requests WHERE id = ${id}`;
    if (!found) throw ApiError.notFound('MODIFICATION_NOT_FOUND', 'Demande de modification introuvable.');
    await lockHospital(tx, found.hospital_id);
    const request = await tx.one`SELECT * FROM appointment_modification_requests WHERE id = ${id} FOR UPDATE`;
    if (request.status !== 'PENDING') {
      throw ApiError.conflict('INVALID_STATUS_TRANSITION', 'Cette demande de modification a déjà été traitée.');
    }
    const appointment = await tx.one`SELECT * FROM appointments WHERE id = ${request.appointment_id} FOR UPDATE`;
    if (approved) {
      const hospital = await findHospital(tx, request.hospital_id);
      await assertSlotFree(tx, hospital, appointment.department, request.new_date, request.new_time_slot,
        { appointmentId: appointment.id, modificationId: request.id });
      await tx.run`UPDATE appointments SET appointment_date = ${request.new_date}, time_slot = ${request.new_time_slot},
        reason = ${request.new_reason}, updated_at = now() WHERE id = ${appointment.id}`;
      if (appointment.status === 'CONFIRMED') await scheduleReminders(tx, appointment.id);
      await notify(tx, appointment, 'MODIFICATION_APPROVED', 'Modification acceptée',
        `${request.hospital_name} : votre rendez-vous est déplacé au ${longDay(request.new_date)}, de ${request.new_time_slot.replace(' - ', ' à ')}.`);
    } else {
      await notify(tx, appointment, 'MODIFICATION_REJECTED', 'Modification refusée',
        `${request.hospital_name} : votre rendez-vous du ${longDay(appointment.appointment_date)}, de ${appointment.time_slot.replace(' - ', ' à ')}, est maintenu.${response ? ` Motif : ${response}` : ''}`);
    }
    return formatModification(await tx.one`UPDATE appointment_modification_requests
      SET status = ${approved ? 'APPROVED' : 'REJECTED'}, hospital_response = ${response}, reviewed_at = now()
      WHERE id = ${request.id} RETURNING *`);
  });
}

module.exports = {
  listHospitals, listSlots, create, update, cancel, getMine, searchMine, searchAll, decide, verifyPass, checkIn,
  statistics, updateSchedule, blockSlot, listBlockedSlots, unblockSlot,
  requestModification, listMyModifications, listPendingModifications, reviewModification
};
