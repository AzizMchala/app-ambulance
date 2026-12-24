const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-only-secret-key-min-32-characters-long-2026';

const app = require('../app');
const User = require('../models/User');
const MedicationReminder = require('../models/MedicationReminder');

let mongoServer;

before(async () => {
  mongoServer = await MongoMemoryServer.create();
  await mongoose.connect(mongoServer.getUri());
});

after(async () => {
  await mongoose.disconnect();
  if (mongoServer) await mongoServer.stop();
});

beforeEach(async () => {
  await Promise.all([User.deleteMany({}), MedicationReminder.deleteMany({})]);
});

async function registerPatient(email = 'patient@test.tn') {
  const res = await request(app)
    .post('/api/auth/register')
    .send({ fullName: 'Patient Test', email, password: 'motdepasse123' });
  assert.equal(res.status, 201);
  return res.body.accessToken;
}

function call(token, method, path = '', body) {
  const req = request(app)[method](`/api/reminders${path}`).set('Authorization', `Bearer ${token}`);
  return body === undefined ? req : req.send(body);
}

const doliprane = {
  medicationName: 'Doliprane',
  dosage: '500 mg',
  scheduleTime: '08:00',
  instructions: 'Pendant le repas'
};

async function createReminder(token, overrides = {}) {
  const res = await call(token, 'post', '', { ...doliprane, ...overrides });
  assert.equal(res.status, 201);
  return res.body;
}

describe('Module E5 — Rappels de médicaments', () => {
  it('crée un rappel avec les valeurs par défaut puis le liste par heure', async () => {
    const token = await registerPatient();
    await createReminder(token, { scheduleTime: '20:00' });
    const morning = await createReminder(token);

    assert.equal(morning.frequency, 'DAILY');
    assert.deepEqual(morning.daysOfWeek, []);
    assert.equal(morning.isActive, true);
    assert.equal(morning.snoozeGestureEnabled, true);
    assert.equal(morning.snoozedUntil, null);
    assert.equal(morning.lastTakenAt, null);
    assert.deepEqual(morning.takenHistory, []);

    const list = await call(token, 'get');
    assert.equal(list.status, 200);
    assert.deepEqual(list.body.map((r) => r.scheduleTime), ['08:00', '20:00']);
  });

  it('refuse les champs invalides (400) avec un message par champ', async () => {
    const token = await registerPatient();
    const res = await call(token, 'post', '', {
      medicationName: 'A',
      dosage: ' ',
      scheduleTime: '24:00',
      frequency: 'WEEKLY',
      daysOfWeek: [],
      instructions: 'x'.repeat(301),
      isActive: 'oui'
    });
    assert.equal(res.status, 400);
    assert.equal(res.body.code, 'VALIDATION_FAILED');
    assert.deepEqual(Object.keys(res.body.fields).sort(), [
      'daysOfWeek', 'dosage', 'instructions', 'isActive', 'medicationName', 'scheduleTime'
    ]);

    const badFrequency = await call(token, 'post', '', { ...doliprane, frequency: 'MONTHLY' });
    assert.equal(badFrequency.status, 400);
    assert.ok(badFrequency.body.fields.frequency);
    assert.equal(await MedicationReminder.countDocuments(), 0);
  });

  it('enregistre certains jours de la semaine, triés et sans doublon', async () => {
    const token = await registerPatient();
    const weekly = await createReminder(token, { frequency: 'WEEKLY', daysOfWeek: [5, 1, 5, 3] });
    assert.deepEqual(weekly.daysOfWeek, [1, 3, 5]);

    const invalid = await call(token, 'post', '', { ...doliprane, frequency: 'WEEKLY', daysOfWeek: [0, 8] });
    assert.equal(invalid.status, 400);
    assert.ok(invalid.body.fields.daysOfWeek);
  });

  const isoDay = (offset) => new Date(Date.now() + offset * 86400000).toISOString().slice(0, 10);

  it('traitement continu par défaut, ou limité avec une date de début et de fin', async () => {
    const token = await registerPatient();
    const continuous = await createReminder(token);
    assert.equal(continuous.startDate, null);
    assert.equal(continuous.endDate, null);

    const limited = await createReminder(token, { startDate: isoDay(0), endDate: isoDay(6) });
    assert.equal(limited.startDate, isoDay(0));
    assert.equal(limited.endDate, isoDay(6));
    const oneDay = await createReminder(token, { startDate: isoDay(1), endDate: isoDay(1) });
    assert.equal(oneDay.endDate, isoDay(1));
  });

  it('refuse les durées de traitement impossibles', async () => {
    const token = await registerPatient();
    const cases = [
      [{ startDate: '2030-01-10', endDate: '2030-01-09' }, 'endDate'],
      [{ startDate: '2030-01-01', endDate: '2031-01-01' }, 'endDate'],
      [{ startDate: '2030-02-30', endDate: '2030-03-05' }, 'startDate'],
      [{ startDate: '2030-01-01' }, 'endDate'],
      [{ endDate: '2030-01-01' }, 'startDate'],
      [{ startDate: 20300101, endDate: '2030-01-05' }, 'startDate'],
      [{ startDate: '2020-01-01', endDate: '2020-01-07' }, 'endDate'],
      // Du mardi 1er au jeudi 3 janvier 2030 : aucun lundi.
      [{ startDate: '2030-01-01', endDate: '2030-01-03', frequency: 'WEEKLY', daysOfWeek: [1] }, 'daysOfWeek']
    ];
    for (const [body, field] of cases) {
      const res = await call(token, 'post', '', { ...doliprane, ...body });
      assert.equal(res.status, 400, JSON.stringify(body));
      assert.deepEqual(Object.keys(res.body.fields), [field], JSON.stringify(body));
    }
    assert.equal(await MedicationReminder.countDocuments(), 0);

    // 365 jours exactement, et un jour choisi qui tombe pendant le traitement : acceptés.
    await createReminder(token, { startDate: '2030-01-01', endDate: '2030-12-31' });
    await createReminder(token, { startDate: '2030-01-01', endDate: '2030-01-03', frequency: 'WEEKLY', daysOfWeek: [2] });
  });

  it('prolonge un traitement sans perdre l\'historique, et annule le report en cours', async () => {
    const token = await registerPatient();
    const { id } = await createReminder(token, { startDate: isoDay(-3), endDate: isoDay(0) });
    await call(token, 'post', `/${id}/confirm-intake`);
    await call(token, 'post', `/${id}/snooze`);

    const res = await call(token, 'put', `/${id}`, { ...doliprane, startDate: isoDay(-3), endDate: isoDay(5) });
    assert.equal(res.status, 200);
    assert.equal(res.body.endDate, isoDay(5));
    assert.equal(res.body.takenHistory.length, 1);
    assert.equal(res.body.snoozedUntil, null);

    const continuous = await call(token, 'put', `/${id}`, doliprane);
    assert.equal(continuous.body.startDate, null);
    assert.equal(continuous.body.endDate, null);
  });

  it('modifie puis supprime un rappel', async () => {
    const token = await registerPatient();
    const { id } = await createReminder(token);

    const updated = await call(token, 'put', `/${id}`, {
      ...doliprane, dosage: '1000 mg', scheduleTime: '09:30', isActive: false, snoozeGestureEnabled: false
    });
    assert.equal(updated.status, 200);
    assert.equal(updated.body.dosage, '1000 mg');
    assert.equal(updated.body.scheduleTime, '09:30');
    assert.equal(updated.body.isActive, false);
    assert.equal(updated.body.snoozeGestureEnabled, false);

    assert.equal((await call(token, 'delete', `/${id}`)).status, 204);
    assert.deepEqual((await call(token, 'get')).body, []);
    assert.equal((await call(token, 'delete', `/${id}`)).status, 404);
    assert.equal((await call(token, 'put', '/pas-un-id', doliprane)).status, 404);
  });

  it('un patient ne peut ni voir ni toucher les rappels d\'un autre (403)', async () => {
    const owner = await registerPatient('owner@test.tn');
    const other = await registerPatient('other@test.tn');
    const { id } = await createReminder(owner);

    assert.deepEqual((await call(other, 'get')).body, []);
    const attempts = [
      await call(other, 'put', `/${id}`, { ...doliprane, medicationName: 'Piraté' }),
      await call(other, 'delete', `/${id}`),
      await call(other, 'post', `/${id}/confirm-intake`),
      await call(other, 'post', `/${id}/snooze`)
    ];
    for (const res of attempts) {
      assert.equal(res.status, 403);
      assert.equal(res.body.code, 'FORBIDDEN');
    }

    const stored = await MedicationReminder.findById(id);
    assert.equal(stored.medicationName, 'Doliprane');
    assert.equal(stored.lastTakenAt, null);
    assert.equal(stored.snoozedUntil, null);
  });

  it('ignore un userId envoyé par le client', async () => {
    const token = await registerPatient('owner@test.tn');
    const { id } = await createReminder(token, { userId: String(new mongoose.Types.ObjectId()) });
    const owner = await User.findOne({ email: 'owner@test.tn' });
    assert.equal(String((await MedicationReminder.findById(id)).userId), String(owner._id));
  });

  it('refuse un visiteur sans jeton (401) et un PARAMEDIC (403)', async () => {
    assert.equal((await request(app).get('/api/reminders')).status, 401);

    const token = await registerPatient('ambulancier@test.tn');
    await User.updateOne({ email: 'ambulancier@test.tn' }, { role: 'PARAMEDIC' });
    const list = await call(token, 'get');
    assert.equal(list.status, 403);
    assert.equal(list.body.code, 'FORBIDDEN');
    assert.equal((await call(token, 'post', '', doliprane)).status, 403);
  });

  it('confirme manuellement chaque prise et annule le report en cours', async () => {
    const token = await registerPatient();
    const { id } = await createReminder(token);
    await call(token, 'post', `/${id}/snooze`);

    const first = await call(token, 'post', `/${id}/confirm-intake`, { note: 'Avec un verre d\'eau' });
    assert.equal(first.status, 200);
    assert.ok(Math.abs(Date.parse(first.body.lastTakenAt) - Date.now()) < 5000);
    assert.equal(first.body.snoozedUntil, null);
    assert.equal(first.body.takenHistory.length, 1);
    assert.equal(first.body.takenHistory[0].note, 'Avec un verre d\'eau');

    const second = await call(token, 'post', `/${id}/confirm-intake`);
    assert.equal(second.status, 200);
    assert.equal(second.body.takenHistory.length, 2);

    const tooLong = await call(token, 'post', `/${id}/confirm-intake`, { note: 'x'.repeat(201) });
    assert.equal(tooLong.status, 400);
  });

  it('reporte de 10 minutes sans jamais marquer le médicament comme pris', async () => {
    const token = await registerPatient();
    const { id } = await createReminder(token);

    const res = await call(token, 'post', `/${id}/snooze`);
    assert.equal(res.status, 200);
    const delay = Date.parse(res.body.snoozedUntil) - Date.now();
    assert.ok(Math.abs(delay - 10 * 60 * 1000) < 5000);
    assert.equal(res.body.lastTakenAt, null);
    assert.deepEqual(res.body.takenHistory, []);
  });

  it('changer l\'heure ou mettre en pause annule le report, et un rappel en pause ne se reporte pas', async () => {
    const token = await registerPatient();
    const { id } = await createReminder(token);

    await call(token, 'post', `/${id}/snooze`);
    const sameTime = await call(token, 'put', `/${id}`, { ...doliprane, dosage: '250 mg' });
    assert.ok(sameTime.body.snoozedUntil);

    const moved = await call(token, 'put', `/${id}`, { ...doliprane, scheduleTime: '10:00' });
    assert.equal(moved.body.snoozedUntil, null);

    await call(token, 'post', `/${id}/snooze`);
    const paused = await call(token, 'put', `/${id}`, { ...doliprane, scheduleTime: '10:00', isActive: false });
    assert.equal(paused.body.snoozedUntil, null);

    const refused = await call(token, 'post', `/${id}/snooze`);
    assert.equal(refused.status, 409);
    assert.equal(refused.body.code, 'REMINDER_PAUSED');
  });
});
