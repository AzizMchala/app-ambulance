const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const { startDatabase, resetDatabase, stopDatabase } = require('./helpers/database');
const app = require('../app');
const { createActor, expectError, gps, sendSos } = require('./helpers/actors');

before(startDatabase);
after(stopDatabase);
beforeEach(resetDatabase);

describe('Module E2 — SOS géolocalisé', () => {
  it('enregistre une alerte, son historique, et ne la double pas quand le téléphone réessaie', async () => {
    const patient = await createActor();
    const body = gps();
    const first = await patient.post('/api/sos', body);
    assert.equal(first.status, 201);
    assert.equal(first.headers.location, `/api/sos/${first.body.id}`);
    assert.equal(first.body.status, 'PENDING');
    assert.equal(first.body.latitude, 36.8065);
    assert.equal(typeof first.body.id, 'number');

    const retry = await patient.post('/api/sos', body);
    assert.equal(retry.status, 200);
    assert.equal(retry.body.id, first.body.id);

    const history = await patient.get(`/api/sos/${first.body.id}/history`);
    assert.deepEqual(history.body.map((h) => [h.oldStatus, h.newStatus]), [[null, 'PENDING']]);
  });

  it('une seule demande active par patient, même avec deux envois simultanés', async () => {
    const patient = await createActor();
    const results = await Promise.all([patient.post('/api/sos', gps()), patient.post('/api/sos', gps())]);
    assert.deepEqual(results.map((r) => r.status).sort(), [201, 409]);
    const refused = results.find((r) => r.status === 409);
    expectError(refused, 409, 'SOS_ALREADY_ACTIVE');
    assert.equal(refused.body.details.activeRequestId, results.find((r) => r.status === 201).body.id);
  });

  it('refuse les positions incomplètes, impossibles ou inventées', async () => {
    const patient = await createActor();
    const manual = { latitude: undefined, longitude: undefined, locationCapturedAt: undefined, locationSource: 'MANUAL' };
    const cases = [
      [{ latitude: null }, 'latitude'],
      [{ latitude: 91 }, 'latitude'],
      [{ longitude: '10' }, 'longitude'],
      [{ locationCapturedAt: null }, 'locationCapturedAt'],
      [{ locationCapturedAt: new Date(Date.now() + 600_000).toISOString() }, 'locationCapturedAt'],
      [{ clientRequestId: 'abc' }, 'clientRequestId'],
      [{ locationSource: 'SATELLITE' }, 'locationSource'],
      [manual, 'address'],
      [{ ...manual, address: 'ici' }, 'address'],
      [{ locationSource: 'MANUAL', address: 'Avenue Habib Bourguiba' }, 'latitude']
    ];
    for (const [overrides, field] of cases) {
      const res = await patient.post('/api/sos', gps(overrides));
      expectError(res, 400, 'VALIDATION_FAILED');
      assert.ok(res.body.fields[field], `${field} : ${JSON.stringify(res.body.fields)}`);
    }
    const accepted = await sendSos(patient, { ...manual, address: '  12 rue de Marseille, Tunis ' });
    assert.equal(accepted.address, '12 rue de Marseille, Tunis');
    assert.equal(accepted.latitude, null);
  });

  it('un patient ne voit jamais les demandes d’un autre', async () => {
    const owner = await createActor();
    const other = await createActor();
    const { id } = await sendSos(owner);
    for (const path of ['', '/status', '/history']) {
      expectError(await other.get(`/api/sos/${id}${path}`), 404, 'SOS_NOT_FOUND');
    }
    expectError(await other.post(`/api/sos/${id}/cancel`), 404, 'SOS_NOT_FOUND');
    assert.equal((await other.get('/api/sos')).body.totalElements, 0);
    assert.equal((await owner.get(`/api/sos/${id}`)).body.status, 'PENDING');
    expectError(await owner.get('/api/sos/abc'), 400, 'INVALID_PARAMETER');
  });

  it('pagine l’historique du plus récent au plus ancien', async () => {
    const patient = await createActor();
    const ids = [];
    for (let i = 0; i < 3; i += 1) {
      const { id } = await sendSos(patient);
      assert.equal((await patient.post(`/api/sos/${id}/cancel`)).body.status, 'CANCELLED');
      ids.unshift(id);
    }
    const page = await patient.get('/api/sos?page=0&size=2');
    assert.deepEqual(page.body.items.map((item) => item.id), ids.slice(0, 2));
    assert.equal(page.body.totalElements, 3);
    assert.equal(page.body.totalPages, 2);
    expectError(await patient.get('/api/sos?size=51'), 400, 'INVALID_PARAMETER');
  });

  it('l’hôpital décide, un refus exige un motif, les transitions sont contrôlées', async () => {
    const [patient, second, hospital] = [await createActor(), await createActor(), await createActor('RESPONDER')];
    const first = await sendSos(patient);
    const refused = await sendSos(second);

    const queue = await hospital.get('/api/responder/sos');
    assert.deepEqual(queue.body.items.map((item) => item.request.id), [first.id, refused.id]);
    assert.equal(queue.body.items[0].patientName, 'Compte PATIENT');

    const path = (id) => `/api/responder/sos/${id}/status`;
    const missing = await hospital.patch(path(refused.id), { status: 'REJECTED' });
    expectError(missing, 400, 'VALIDATION_FAILED');
    assert.equal(missing.body.fields.message, 'RequiredForRejection');
    assert.equal((await hospital.patch(path(refused.id), { status: 'REJECTED', message: 'Hors secteur' })).status, 200);

    assert.equal((await hospital.patch(path(first.id), { status: 'ACCEPTED' })).body.request.status, 'ACCEPTED');
    const back = await hospital.patch(path(first.id), { status: 'PENDING' });
    expectError(back, 409, 'INVALID_STATUS_TRANSITION');
    assert.equal(back.body.details.currentStatus, 'ACCEPTED');
    expectError(await patient.post(`/api/sos/${first.id}/cancel`), 409, 'INVALID_STATUS_TRANSITION');

    const seen = await second.get(`/api/sos/${refused.id}/status`);
    assert.equal(seen.body.decisionMessage, 'Hors secteur');
    assert.equal((await hospital.get('/api/responder/sos?status=REJECTED')).body.totalElements, 1);
  });

  it('sépare les espaces patient et hôpital', async () => {
    const [patient, hospital, paramedic] = [await createActor(), await createActor('RESPONDER'), await createActor('PARAMEDIC')];
    assert.equal((await request(app).get('/api/sos')).status, 401);
    expectError(await patient.get('/api/responder/sos'), 403, 'FORBIDDEN');
    expectError(await paramedic.get('/api/responder/sos'), 403, 'FORBIDDEN');
    expectError(await hospital.post('/api/sos', gps()), 403, 'FORBIDDEN');
  });
});
