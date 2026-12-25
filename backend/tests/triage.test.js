const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');

const { startDatabase, resetDatabase, stopDatabase } = require('./helpers/database');

const app = require('../app');
const EmergencyTriage = require('../models/EmergencyTriage');
const User = require('../models/User');
const PatientProfile = require('../models/PatientProfile');

before(async () => {
  await startDatabase();
});

after(async () => {
  await stopDatabase();
});

beforeEach(async () => {
  await resetDatabase();
});

describe('Triage Vocal IA (/api/triage/voice)', () => {
  it('analyse une urgence cardiaque P0 en mode invité et génère la fiche régulateur', async () => {
    const res = await request(app)
      .post('/api/triage/voice')
      .send({
        transcript: 'Mon père a une douleur dans la poitrine et respire mal, on est avenue Habib Bourguiba'
      });

    assert.equal(res.status, 201);
    assert.equal(res.body.severity, 'P0');
    assert.equal(res.body.severityLabel, 'P0 Vital');
    assert.ok(res.body.symptoms.includes('Douleur thoracique'));
    assert.ok(res.body.symptoms.includes('Détresse respiratoire'));
    assert.match(res.body.location, /Habib Bourguiba/i);
    assert.equal(res.body.dispatchUnit, 'Ambulance réanimatrice (SMUR)');
    assert.equal(res.body.immediateInstructions.length, 3);
    assert.deepEqual(res.body.immediateInstructions, [
      'Ambulance demandée',
      'Restez avec lui',
      'Ne lui donnez rien à boire'
    ]);
    assert.match(res.body.regulatorBrief, /P0 VITAL/);

    const saved = await request(app).get(`/api/triage/${res.body.id}`);
    assert.equal(saved.status, 200);
    assert.equal(saved.body.id, res.body.id);
  });

  it('enrichit le résumé médecin avec le dossier médical quand le patient est connecté', async () => {
    const reg = await request(app)
      .post('/api/auth/register')
      .send({
        fullName: 'Sami Ben Salah',
        email: 'sami.triage@test.tn',
        password: 'motdepasse123'
      });
    const token = reg.body.accessToken;

    await request(app)
      .put('/api/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({
        fullName: 'Sami Ben Salah',
        bloodType: 'O-',
        allergies: 'Aspirine'
      });

    const res = await request(app)
      .post('/api/triage/voice')
      .set('Authorization', `Bearer ${token}`)
      .send({
        transcript: 'Accident de moto devant la clinique Pasteur, fracture ouverte'
      });

    assert.equal(res.status, 201);
    assert.equal(res.body.severity, 'P1');
    assert.match(res.body.regulatorBrief, /O-/);
    assert.match(res.body.regulatorBrief, /Aspirine/);
  });

  it('refuse une transcription vide ou trop courte (400)', async () => {
    const res = await request(app)
      .post('/api/triage/voice')
      .send({ transcript: 'aide' });

    assert.equal(res.status, 400);
    assert.equal(res.body.code, 'VALIDATION_FAILED');
  });
});
