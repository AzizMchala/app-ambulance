const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { startDatabase, resetDatabase, stopDatabase } = require('./helpers/database');
const { createActor, expectError, sendSos } = require('./helpers/actors');

before(startDatabase);
after(stopDatabase);
beforeEach(resetDatabase);

async function run(actor, action, body) {
  const res = await actor.post(`/api/fleet/${action}`, body);
  assert.equal(res.status, 200, `${action} : ${JSON.stringify(res.body)}`);
  return res.body.id;
}

const read = async (actor) => (await actor.get('/api/fleet')).body;
const vehicleOf = async (actor, id) => (await read(actor)).vehicles.find((v) => v.id === id);

const vehicleBody = (overrides = {}) => ({
  registration: `${crypto.randomInt(100, 999)} TU ${crypto.randomInt(1000, 9999)}`,
  label: 'Ambulance 1', vehicleType: 'MEDICALIZED', governorate: 'Tunis', ...overrides
});

/** Parc minimal : un ambulancier validé au volant d'un véhicule disponible. */
async function readyFleet() {
  const admin = await createActor('ADMIN');
  const driver = await createActor('PARAMEDIC', 'Karim Trabelsi');
  const profileId = await run(admin, 'profile', { userId: driver.id, professionalId: `P-${driver.id}` });
  await run(admin, 'approve', { id: profileId, version: 0, approved: true });
  const teamId = await run(admin, 'team', { name: 'Équipe A', members: [{ name: 'Dr Salma', specialty: 'Urgentiste' }] });
  const vehicleId = await run(admin, 'vehicle', vehicleBody({ userId: driver.id, teamId }));
  return { admin, driver, teamId, vehicleId };
}

describe('Module E3 — Flotte d’ambulances', () => {
  it('attribue une ambulance à un SOS accepté et suit la mission jusqu’à la clôture', async () => {
    const { driver, vehicleId } = await readyFleet();
    const [patient, hospital] = [await createActor(), await createActor('RESPONDER')];
    const sos = await sendSos(patient);

    const early = await vehicleOf(hospital, vehicleId);
    expectError(await hospital.post('/api/fleet/reserve', { id: vehicleId, version: early.version, sosId: sos.id }), 409, 'unavailable');
    await hospital.patch(`/api/responder/sos/${sos.id}/status`, { status: 'ACCEPTED' });
    assert.deepEqual((await read(hospital)).requests.map((r) => r.id), [sos.id]);

    const missionId = await run(hospital, 'reserve', { id: vehicleId, version: early.version, sosId: sos.id });
    assert.equal((await vehicleOf(hospital, vehicleId)).status, 'ASSIGNED');
    expectError(await hospital.patch(`/api/responder/sos/${sos.id}/status`, { status: 'COMPLETED' }), 409, 'mission_active');

    const mine = (await read(driver)).missions[0];
    assert.equal(mine.id, missionId);
    assert.equal(mine.active_flag, 1);
    assert.equal(mine.latitude, 36.8065);
    expectError(await driver.post('/api/fleet/advance', { id: missionId, version: 0, status: 'ON_SITE' }), 409, 'unavailable');

    const steps = ['EN_ROUTE', 'ON_SITE', 'TRANSPORTING', 'ARRIVED', 'COMPLETED'];
    for (const [version, status] of steps.entries()) await run(driver, 'advance', { id: missionId, version, status });
    assert.equal((await patient.get(`/api/sos/${sos.id}`)).body.status, 'COMPLETED');
    assert.equal((await vehicleOf(hospital, vehicleId)).status, 'AVAILABLE');
    const closed = (await read(hospital)).missions[0];
    assert.equal(closed.active_flag, null);
    assert.equal(closed.latitude, null);
    assert.deepEqual((await patient.get(`/api/sos/${sos.id}/history`)).body.map((h) => h.newStatus),
      ['PENDING', 'ACCEPTED', 'IN_PROGRESS', 'COMPLETED']);
  });

  it('annuler une mission partie remet la demande en attente d’affectation', async () => {
    const { driver, vehicleId } = await readyFleet();
    const [patient, hospital] = [await createActor(), await createActor('RESPONDER')];
    const sos = await sendSos(patient);
    await hospital.patch(`/api/responder/sos/${sos.id}/status`, { status: 'ACCEPTED' });
    const { version } = await vehicleOf(hospital, vehicleId);
    const missionId = await run(hospital, 'reserve', { id: vehicleId, version, sosId: sos.id });
    await run(driver, 'advance', { id: missionId, version: 0, status: 'EN_ROUTE' });
    await run(hospital, 'advance', { id: missionId, version: 1, status: 'CANCELLED' });
    const status = (await patient.get(`/api/sos/${sos.id}/status`)).body;
    assert.equal(status.status, 'ACCEPTED');
    assert.equal(status.decisionMessage, 'Nouvelle affectation attendue.');
    assert.deepEqual((await read(hospital)).requests.map((r) => r.id), [sos.id]);
  });

  it('deux régulateurs ne peuvent pas prendre la même ambulance', async () => {
    const { vehicleId } = await readyFleet();
    const hospital = await createActor('RESPONDER');
    const requests = [await sendSos(await createActor()), await sendSos(await createActor())];
    for (const { id } of requests) await hospital.patch(`/api/responder/sos/${id}/status`, { status: 'ACCEPTED' });
    const { version } = await vehicleOf(hospital, vehicleId);
    const results = await Promise.all(requests.map(({ id }) => hospital.post('/api/fleet/reserve', { id: vehicleId, version, sosId: id })));
    assert.deepEqual(results.map((r) => r.status).sort(), [200, 409]);
  });

  it('un ambulancier ne voit et ne modifie que son véhicule', async () => {
    const { admin, driver, vehicleId } = await readyFleet();
    const otherId = await run(admin, 'vehicle', vehicleBody({ label: 'Ambulance 2' }));
    const view = await read(driver);
    assert.deepEqual(view.vehicles.map((v) => v.id), [vehicleId]);
    assert.equal(view.dispatcher, false);
    assert.deepEqual(view.accounts, []);
    expectError(await driver.post('/api/fleet/availability', { id: otherId, version: 0, status: 'OUT_OF_SERVICE' }), 403, 'forbidden');
    expectError(await driver.post('/api/fleet/archive', { id: vehicleId, version: 0 }), 403, 'forbidden');
    const other = (await read(admin)).vehicles.find((v) => v.id === otherId);
    expectError(await driver.get(`/api/fleet/history/${other.qr_key}`), 404, 'unknown_vehicle');

    // Un ambulancier sans fiche ouvre un espace vide, sans erreur.
    const newcomer = await createActor('PARAMEDIC');
    assert.deepEqual((await read(newcomer)).vehicles, []);
    expectError(await (await createActor()).get('/api/fleet'), 403, 'FORBIDDEN');
    // Un régulateur consulte tout mais ne gère pas le parc.
    expectError(await (await createActor('RESPONDER')).post('/api/fleet/vehicle', vehicleBody()), 403, 'forbidden');
  });

  it('refuse une fiche modifiée entre-temps, une plaque en double et une commande inconnue', async () => {
    const admin = await createActor('ADMIN');
    const body = vehicleBody();
    const id = await run(admin, 'vehicle', body);
    await run(admin, 'vehicle', { ...body, id, version: 0, label: 'Renommée' });
    expectError(await admin.post('/api/fleet/vehicle', { ...body, id, version: 0 }), 409, 'version_conflict');
    expectError(await admin.post('/api/fleet/vehicle', body), 409, 'duplicate');
    expectError(await admin.post('/api/fleet/toString', {}), 400, 'invalid_field');
    expectError(await admin.post('/api/fleet/vehicle', vehicleBody({ governorate: 'Paris' })), 400, 'invalid_field');
  });

  it('tient le carnet, l’équipement, les créneaux et l’historique', async () => {
    const { admin, driver, vehicleId } = await readyFleet();
    const entry = async (actor, body) => actor.post('/api/fleet/logbook', { id: vehicleId, version: (await vehicleOf(admin, vehicleId)).version, ...body });
    assert.equal((await entry(driver, { kind: 'reading', odometer: 1000 })).status, 200);
    assert.equal((await entry(driver, { kind: 'fuel', odometer: 1200, fuelLevel: 90, litres: 40.5, amount: 98.125 })).status, 200);
    expectError(await entry(driver, { kind: 'reading', odometer: 900 }), 409, 'odometer');
    expectError(await entry(driver, { kind: 'insurance', dueDate: '2030-01-01' }), 403, 'forbidden');
    assert.equal((await entry(admin, { kind: 'insurance', dueDate: '2030-01-01', referenceNo: 'A-12' })).status, 200);

    const now = Date.now();
    const slot = (from, to) => ({ ambulanceId: vehicleId, startAt: new Date(now + from * 3.6e6).toISOString(), endAt: new Date(now + to * 3.6e6).toISOString() });
    await run(driver, 'slot', slot(1, 3));
    expectError(await driver.post('/api/fleet/slot', slot(2, 4)), 409, 'overlap');
    const equipmentId = await run(driver, 'equipment', { ambulanceId: vehicleId, name: 'Défibrillateur', quantity: 1, operational: true });

    const patient = await createActor();
    const available = await patient.get('/api/sos/available-ambulances');
    assert.equal(available.headers['cache-control'], 'no-store');
    assert.deepEqual(available.body, [{
      label: 'Ambulance 1', governorate: 'Tunis', bodyStyle: 'VAN', vehicleType: 'MEDICALIZED',
      specialties: [{ name: 'Urgentiste', quantity: 1 }], equipment: [{ name: 'Défibrillateur', quantity: 1 }]
    }]);

    await run(driver, 'deleteEquipment', { id: equipmentId, version: 0, ambulanceId: vehicleId });
    const { version } = await vehicleOf(admin, vehicleId);
    await run(admin, 'availability', { id: vehicleId, version, status: 'MAINTENANCE', reason: 'Freins' });
    const vehicle = await vehicleOf(admin, vehicleId);
    assert.equal(vehicle.status, 'MAINTENANCE');
    assert.deepEqual((await patient.get('/api/sos/available-ambulances')).body, []);

    const history = (await driver.get(`/api/fleet/history/${vehicle.qr_key}`)).body;
    assert.equal(history.logbook[0].litres, 40.5);
    assert.ok(history.events.some((e) => e.detail === 'Maintenance · Freins'));
    assert.ok(history.events.some((e) => e.detail === 'Suppression · 1 × Défibrillateur'));
  });

  it('un conducteur créé dans la flotte n’obtient aucun accès de connexion', async () => {
    const admin = await createActor('ADMIN');
    await run(admin, 'createDriver', { name: 'Conducteur local', professionalId: 'L-1', approved: true });
    const [profile] = (await read(admin)).profiles;
    assert.equal(profile.local_driver, 1);
    assert.deepEqual((await admin.get('/api/admin/staff')).body, []);
  });
});
