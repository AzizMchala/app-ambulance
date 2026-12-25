const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const { startDatabase, resetDatabase, stopDatabase } = require('./helpers/database');
const { db } = require('../config/database');
const { processDueReminders } = require('../services/notificationService');
const { createActor, expectError } = require('./helpers/actors');

before(startDatabase);
after(stopDatabase);
beforeEach(resetDatabase);

/** Prochain mercredi à plus d'une semaine : jour ouvré dans tous les établissements. */
function nextWednesday(weeks = 1) {
  const date = new Date(Date.now() + weeks * 7 * 86_400_000);
  date.setUTCDate(date.getUTCDate() + ((3 - date.getUTCDay() + 7) % 7));
  return date.toISOString().slice(0, 10);
}

const booking = (overrides = {}) => ({
  hospitalId: 1, hospitalName: 'ignoré', department: 'Cardiologie', appointmentDate: nextWednesday(),
  timeSlot: '09:00 - 09:30', reason: 'Contrôle annuel', ...overrides
});

async function book(patient, overrides) {
  const res = await patient.post('/api/appointments', booking(overrides));
  assert.equal(res.status, 201, JSON.stringify(res.body));
  return res.body;
}

const isFree = async (actor, date, slot) => {
  const res = await actor.get(`/api/hospitals/1/slots?department=Cardiologie&date=${date}`);
  return res.body.find((item) => item.slot === slot)?.isAvailable;
};

describe('Module E4 — Rendez-vous', () => {
  it('réserve un créneau, le confirme, prévient le patient et contrôle son pass QR une seule fois', async () => {
    const [patient, hospital] = [await createActor('PATIENT', 'Leïla Mansour'), await createActor('RESPONDER')];
    const appointment = await book(patient);
    assert.equal(appointment.hospitalName, 'Hôpital Habib Bourguiba');
    assert.equal(appointment.qrToken, null);
    assert.equal(await isFree(patient, booking().appointmentDate, '09:00 - 09:30'), false);

    const queue = await hospital.get('/api/responder/appointments?status=PENDING&search=mansour');
    assert.equal(queue.body.items[0].patientName, 'Leïla Mansour');
    const decision = `/api/responder/appointments/${appointment.id}/decision`;
    const accepted = await hospital.post(decision, { status: 'CONFIRMED' });
    assert.equal(accepted.status, 200);
    assert.equal(accepted.body.qrToken, null);
    expectError(await hospital.post(decision, { status: 'REJECTED' }), 409, 'INVALID_STATUS_TRANSITION');

    const { qrToken } = (await patient.get(`/api/appointments/${appointment.id}`)).body;
    assert.match(qrToken, /^PASS-[0-9A-F]{32}$/);
    const notifications = (await patient.get('/api/notifications')).body;
    assert.equal(notifications.items[0].type, 'ACCEPTED');
    assert.deepEqual((await patient.get('/api/notifications/unread-count')).body, { unreadCount: 1 });

    expectError(await hospital.post('/api/responder/appointments/verify-qr?staffHospitalId=2', { token: qrToken }), 403, 'WRONG_HOSPITAL');
    expectError(await hospital.post('/api/responder/appointments/verify-qr', { token: 'PASS-X' }), 404, 'INVALID_QR_TOKEN');
    assert.equal((await hospital.post('/api/responder/appointments/verify-qr', { token: qrToken })).body.patientName, 'Leïla Mansour');
    const checkIn = `/api/responder/appointments/${appointment.id}/check-in`;
    assert.equal((await hospital.post(checkIn)).body.checkedIn, true);
    expectError(await hospital.post(checkIn), 409, 'ALREADY_CHECKED_IN');
  });

  it('deux patients ne prennent jamais le même créneau', async () => {
    const patients = [await createActor(), await createActor()];
    const results = await Promise.all(patients.map((patient) => patient.post('/api/appointments', booking())));
    assert.deepEqual(results.map((r) => r.status).sort(), [201, 409]);
    expectError(results.find((r) => r.status === 409), 409, 'APPOINTMENT_SLOT_TAKEN');
  });

  it('refuse une date passée, un créneau inexistant, fermé ou bloqué', async () => {
    const [patient, hospital] = [await createActor(), await createActor('RESPONDER')];
    const date = nextWednesday();
    const past = await patient.post('/api/appointments', booking({ appointmentDate: '2020-01-01', reason: 'abc' }));
    expectError(past, 400, 'VALIDATION_FAILED');
    assert.deepEqual(Object.keys(past.body.fields).sort(), ['appointmentDate', 'reason']);
    expectError(await patient.post('/api/appointments', booking({ timeSlot: '03:00 - 03:30' })), 409, 'APPOINTMENT_SLOT_TAKEN');
    const sunday = new Date(Date.parse(`${date}T00:00:00Z`) + 4 * 86_400_000).toISOString().slice(0, 10);
    expectError(await patient.post('/api/appointments', booking({ appointmentDate: sunday })), 409, 'APPOINTMENT_SLOT_TAKEN');

    const blocked = await hospital.post('/api/responder/appointments/hospitals/blocked-slots', { hospitalId: 1, blockedDate: date });
    assert.equal(blocked.status, 201);
    assert.equal(await isFree(patient, date, '10:00 - 10:30'), false);
    expectError(await patient.post('/api/appointments', booking()), 409, 'APPOINTMENT_SLOT_TAKEN');
    assert.equal((await hospital.delete(`/api/responder/appointments/hospitals/blocked-slots/${blocked.body.id}`)).status, 204);
    assert.equal(await isFree(patient, date, '10:00 - 10:30'), true);
  });

  it('déplace un rendez-vous confirmé après accord de l’hôpital', async () => {
    const [patient, hospital] = [await createActor(), await createActor('RESPONDER')];
    const { id } = await book(patient);
    await hospital.post(`/api/responder/appointments/${id}/decision`, { status: 'CONFIRMED' });
    const move = { newDate: nextWednesday(2), newTimeSlot: '10:00 - 10:30', newReason: 'Empêchement professionnel' };
    const request = await patient.post(`/api/appointments/${id}/modifications`, move);
    assert.equal(request.status, 201);
    expectError(await patient.post(`/api/appointments/${id}/modifications`, move), 409, 'MODIFICATION_ALREADY_PENDING');
    assert.equal(await isFree(patient, move.newDate, move.newTimeSlot), false);

    assert.equal((await hospital.get('/api/responder/appointments/modifications')).body.totalElements, 1);
    const review = `/api/responder/appointments/modifications/${request.body.id}/review`;
    assert.equal((await hospital.post(review, { approved: true })).body.status, 'APPROVED');
    expectError(await hospital.post(review, { approved: false }), 409, 'INVALID_STATUS_TRANSITION');
    const moved = (await patient.get(`/api/appointments/${id}`)).body;
    assert.equal(moved.appointmentDate, move.newDate);
    assert.equal(moved.timeSlot, move.newTimeSlot);
    assert.equal(await isFree(patient, nextWednesday(), '09:00 - 09:30'), true);
  });

  it('envoie les rappels à l’heure de Tunis, une fois, et jamais pour un rendez-vous annulé', async () => {
    const [patient, hospital] = [await createActor(), await createActor('RESPONDER')];
    const kept = await book(patient);
    const dropped = await book(patient, { timeSlot: '10:00 - 10:30' });
    for (const { id } of [kept, dropped]) await hospital.post(`/api/responder/appointments/${id}/decision`, { status: 'CONFIRMED' });

    const planned = await db.rows`SELECT scheduled_time FROM scheduled_reminders WHERE appointment_id = ${kept.id} ORDER BY scheduled_time`;
    // 09:00 à Tunis = 08:00 UTC, moins une heure.
    assert.equal(planned[1].scheduled_time.toISOString(), `${kept.appointmentDate}T07:00:00.000Z`);

    await patient.post(`/api/appointments/${dropped.id}/cancel`);
    await db.run`UPDATE scheduled_reminders SET scheduled_time = now() - interval '1 minute' WHERE reminder_type = 'REMINDER_24H'`;
    assert.equal(await processDueReminders(), 1);
    assert.equal(await processDueReminders(), 0);
    const types = (await patient.get('/api/notifications')).body.items.map((item) => item.type);
    assert.deepEqual(types, ['REMINDER_24H', 'ACCEPTED', 'ACCEPTED']);
    assert.equal((await patient.post('/api/notifications/read-all')).status, 204);
    assert.deepEqual((await patient.get('/api/notifications/unread-count')).body, { unreadCount: 0 });
  });

  it('protège les rendez-vous et les notifications d’un autre patient', async () => {
    const [owner, other, hospital] = [await createActor(), await createActor(), await createActor('RESPONDER')];
    const { id } = await book(owner);
    await hospital.post(`/api/responder/appointments/${id}/decision`, { status: 'CONFIRMED' });
    expectError(await other.get(`/api/appointments/${id}`), 404, 'APPOINTMENT_NOT_FOUND');
    expectError(await other.post(`/api/appointments/${id}/cancel`), 404, 'APPOINTMENT_NOT_FOUND');
    const [notification] = (await owner.get('/api/notifications')).body.items;
    expectError(await other.post(`/api/notifications/${notification.id}/read`), 404, 'NOTIFICATION_NOT_FOUND');
    expectError(await other.get('/api/responder/appointments'), 403, 'FORBIDDEN');
    assert.equal((await other.get('/api/appointments')).body.totalElements, 0);
  });

  it('filtre, trie sans injection et calcule les statistiques', async () => {
    const [patient, hospital] = [await createActor(), await createActor('ADMIN')];
    await book(patient, { timeSlot: '08:00 - 08:30', reason: 'Bilan 100% complet' });
    await book(patient, { hospitalId: 2, department: 'Médecine Générale' });
    const find = async (query) => (await patient.get(`/api/appointments?${query}`)).body.totalElements;
    assert.equal(await find('search=100%25'), 1);
    assert.equal(await find('search=_'), 0);
    assert.equal(await find('hospitalId=2'), 1);
    assert.equal(await find('sortBy=id;DROP TABLE users&sortOrder=ASC'), 2);
    expectError(await patient.get('/api/appointments?date=demain'), 400, 'INVALID_PARAMETER');
    const stats = (await hospital.get('/api/responder/appointments/statistics?hospitalId=1')).body;
    assert.equal(stats.totalAppointments, 1);
    assert.equal(stats.monthlyBreakdown.length, 12);
    const bad = await hospital.put('/api/responder/appointments/hospitals/1/schedule',
      { workingHoursStart: '18:00', workingHoursEnd: '08:00', slotDurationMinutes: 30, availableDays: '1,9' });
    assert.deepEqual(Object.keys(bad.body.fields).sort(), ['availableDays', 'workingHoursEnd']);
  });
});
