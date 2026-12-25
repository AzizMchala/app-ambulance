const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const { startDatabase, resetDatabase, stopDatabase } = require('./helpers/database');
const { createActor, expectError, sendSos } = require('./helpers/actors');

before(startDatabase);
after(stopDatabase);
beforeEach(resetDatabase);

const ok = (res, status = 200) => {
  assert.equal(res.status, status, JSON.stringify(res.body));
  return res.body;
};

async function scene() {
  const [admin, hospital, driver] = [await createActor('ADMIN'), await createActor('RESPONDER'), await createActor('PARAMEDIC', 'Karim Trabelsi')];
  const profile = ok(await admin.post('/api/fleet/profile', { userId: driver.id, professionalId: 'P-1' }));
  ok(await admin.post('/api/fleet/approve', { id: profile.id, version: 0, approved: true }));
  const vehicle = async (registration, userId) =>
    String(ok(await admin.post('/api/fleet/vehicle', { registration, label: registration, vehicleType: 'BASIC', userId })).id);
  return { admin, hospital, driver, ambulanceId: await vehicle('111 TU 1111', driver.id), otherId: await vehicle('222 TU 2222', null) };
}

async function departedMission({ hospital, driver, ambulanceId }) {
  const patient = await createActor('PATIENT', 'Nour Haddad');
  const sos = await sendSos(patient);
  ok(await hospital.patch(`/api/responder/sos/${sos.id}/status`, { status: 'ACCEPTED' }));
  const mission = ok(await hospital.post('/api/fleet/reserve', { id: Number(ambulanceId), version: 0, sosId: sos.id }));
  ok(await driver.post('/api/fleet/advance', { id: mission.id, version: 0, status: 'EN_ROUTE' }));
  return { missionId: String(mission.id), sosId: String(sos.id), patient };
}

const member = (overrides = {}) => ({ firstName: 'Sonia', lastName: 'Gharbi', role: 'INFIRMIER', phone: '+216 22 333 444', ...overrides });

describe('Module E6 — Équipage et rapport d’intervention', () => {
  it('compose l’équipe d’une ambulance du parc, sans double affectation', async () => {
    const { hospital, driver, ambulanceId, otherId } = await scene();
    const nurse = ok(await hospital.post('/api/crew-members', member()), 201);
    const doctor = ok(await hospital.post('/api/crew-members', member({ firstName: 'Ali', role: 'MEDECIN' })), 201);
    assert.equal(typeof nurse.id, 'string');

    const team = ok(await hospital.post(`/api/ambulances/${ambulanceId}/crew`, { memberIds: [nurse.id, doctor.id] }));
    assert.equal(team.teamCount, 2);
    assert.equal(team.compositionSummary, 'Médecin + Infirmier');
    expectError(await hospital.post(`/api/ambulances/${otherId}/crew`, { memberIds: [nurse.id] }), 409, 'MEMBER_ALREADY_ASSIGNED');
    assert.deepEqual(ok(await hospital.get('/api/crew-members/unassigned')), []);

    assert.equal((await hospital.delete(`/api/ambulances/${ambulanceId}/crew/${nurse.id}`)).status, 204);
    assert.equal((await hospital.delete(`/api/crew-members/${doctor.id}`)).status, 204);
    assert.equal(ok(await driver.get(`/api/ambulances/${ambulanceId}/crew`)).teamCount, 0);
    assert.deepEqual(ok(await driver.get('/api/crew-members')).map((m) => m.id), [nurse.id]);
    expectError(await driver.get(`/api/ambulances/${otherId}/crew`), 404, 'AMBULANCE_NOT_FOUND');
    expectError(await driver.post('/api/crew-members', member()), 403, 'FORBIDDEN');
    expectError(await (await createActor()).get('/api/crew-members'), 403, 'FORBIDDEN');
    const invalid = await hospital.post('/api/crew-members', member({ role: 'PILOTE', email: 'x', phone: 'abc' }));
    assert.deepEqual(Object.keys(invalid.body.fields).sort(), ['email', 'phone', 'role']);
  });

  it('rédige le rapport d’une mission réelle, le soumet, puis le verrouille', async () => {
    const context = await scene();
    const { hospital, driver } = context;
    const { missionId, sosId } = await departedMission(context);

    const [mission] = ok(await driver.get('/api/reports/pending-missions'));
    assert.equal(mission.missionId, missionId);
    assert.equal(mission.callerName, 'Nour Haddad');
    assert.ok(mission.departureTime);

    const report = ok(await driver.post('/api/reports', {
      missionId, patientName: 'Nour Haddad', patientAge: 34, heartRate: 92, temperature: 37.2, bloodGlucose: 1,
      victimStatus: 'ALIVE', departureTime: mission.departureTime
    }), 201);
    assert.match(report.interventionId, /^INT-\d{4}-\d{5}$/);
    assert.equal(report.sosId, sosId);
    assert.equal(report.status, 'DRAFT');
    assert.equal(report.temperature, 37.2);
    assert.deepEqual(ok(await driver.get('/api/reports/pending-missions')), []);
    expectError(await driver.post('/api/reports', { missionId }), 409, 'REPORT_ALREADY_EXISTS');

    const path = `/api/reports/${report.id}`;
    const incomplete = await driver.post(`${path}/submit`);
    expectError(incomplete, 400, 'VALIDATION_FAILED');
    assert.ok(incomplete.body.fields.briefDescription);
    const edited = ok(await driver.put(path, { ...report, briefDescription: 'Malaise à domicile', temperature: null }));
    assert.equal(edited.temperature, null);
    assert.equal(ok(await driver.post(`${path}/submit`)).status, 'SUBMITTED');
    expectError(await driver.put(path, edited), 409, 'REPORT_LOCKED');
    expectError(await hospital.delete(path), 409, 'REPORT_LOCKED');
    assert.equal(ok(await hospital.get(`/api/reports/mission/${missionId}`)).authorName, 'Karim Trabelsi');
    assert.equal(ok(await hospital.get('/api/reports?status=DRAFT')).length, 0);
  });

  it('refuse les valeurs cliniques impossibles et un décès sans constat', async () => {
    const context = await scene();
    const { missionId } = await departedMission(context);
    const invalid = await context.driver.post('/api/reports', {
      missionId, patientAge: 200, glasgowScore: 2, oxygenSaturation: 101, painScoreEVA: 1.5, departureTime: '2026-01-01T10:00:00'
    });
    expectError(invalid, 400, 'VALIDATION_FAILED');
    assert.deepEqual(Object.keys(invalid.body.fields).sort(), ['departureTime', 'glasgowScore', 'oxygenSaturation', 'painScoreEVA', 'patientAge']);
    const death = await context.driver.post('/api/reports', {
      missionId, status: 'SUBMITTED', victimStatus: 'DECEASED_ARRIVAL', briefDescription: 'Constat'
    });
    assert.deepEqual(Object.keys(death.body.fields).sort(), ['deathConfirmationTime', 'deathConfirmedByDoctor']);
    // Jamais d'ambulance inventée.
    expectError(await context.driver.post('/api/reports', { ambulanceId: '999999' }), 404, 'AMBULANCE_NOT_FOUND');
    expectError(await context.driver.post('/api/reports', {}), 400, 'VALIDATION_FAILED');
  });

  it('un ambulancier ne lit pas les rapports des autres équipes', async () => {
    const context = await scene();
    const { missionId } = await departedMission(context);
    const { id } = ok(await context.driver.post('/api/reports', { missionId }), 201);
    const stranger = await createActor('PARAMEDIC');
    expectError(await stranger.get(`/api/reports/${id}`), 404, 'REPORT_NOT_FOUND');
    assert.deepEqual(ok(await stranger.get('/api/reports')), []);
    assert.equal((await context.driver.delete(`/api/reports/${id}`)).status, 204);
  });
});
