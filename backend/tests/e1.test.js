const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const mongoose = require('mongoose');
const bcrypt = require('bcryptjs');
const { MongoMemoryServer } = require('mongodb-memory-server');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-only-secret-key-min-32-characters-long-2026';

const app = require('../app');
const User = require('../models/User');
const PatientProfile = require('../models/PatientProfile');
const EmergencyContact = require('../models/EmergencyContact');

let mongoServer;

before(async () => {
  mongoServer = await MongoMemoryServer.create();
  await mongoose.connect(mongoServer.getUri());
  await EmergencyContact.syncIndexes();
});

after(async () => {
  await mongoose.disconnect();
  if (mongoServer) {
    await mongoServer.stop();
  }
});

beforeEach(async () => {
  await Promise.all([
    User.deleteMany({}),
    PatientProfile.deleteMany({}),
    EmergencyContact.deleteMany({})
  ]);
});

async function registerPatient(overrides = {}) {
  const email = overrides.email || `patient-${Date.now()}-${Math.random()}@test.tn`;
  const res = await request(app)
    .post('/api/auth/register')
    .send({
      fullName: overrides.fullName || 'Elyes Ben Moussa',
      email,
      phone: overrides.phone ?? '+216 22 111 222',
      password: overrides.password || 'motdepasse123'
    });
  assert.equal(res.status, 201);
  return { token: res.body.accessToken, user: res.body.user, email };
}

describe('Module E1 — Auth, Profil patient & Contacts d\'urgence', () => {
  it('inscription, connexion et /api/auth/me fonctionnent', async () => {
    const { token, email } = await registerPatient();

    const me = await request(app)
      .get('/api/auth/me')
      .set('Authorization', `Bearer ${token}`);
    assert.equal(me.status, 200);
    assert.equal(me.body.email, email);
    assert.equal(me.body.role, 'PATIENT');

    const login = await request(app)
      .post('/api/auth/login')
      .send({ email, password: 'motdepasse123' });
    assert.equal(login.status, 200);
    assert.ok(login.body.accessToken);
  });

  it('refuse email dupliqué (409), mauvais mot de passe (401) et champs invalides (400)', async () => {
    const { email } = await registerPatient({ email: 'dup@test.tn' });

    const dup = await request(app)
      .post('/api/auth/register')
      .send({ fullName: 'Test', email, password: 'motdepasse123' });
    assert.equal(dup.status, 409);
    assert.equal(dup.body.code, 'EMAIL_TAKEN');

    const badPass = await request(app)
      .post('/api/auth/login')
      .send({ email, password: 'wrong' });
    assert.equal(badPass.status, 401);
    assert.equal(badPass.body.code, 'INVALID_CREDENTIALS');

    const invalid = await request(app)
      .post('/api/auth/register')
      .send({ fullName: 'A', email: 'bad', password: '123' });
    assert.equal(invalid.status, 400);
    assert.equal(invalid.body.code, 'VALIDATION_FAILED');
    assert.ok(invalid.body.fields.fullName);
    assert.ok(invalid.body.fields.email);
    assert.ok(invalid.body.fields.password);
  });

  it('GET /api/profile retourne champs médicaux null puis PUT effectue un upsert', async () => {
    const { token } = await registerPatient({ fullName: 'Sarra Trabelsi' });

    const initial = await request(app)
      .get('/api/profile')
      .set('Authorization', `Bearer ${token}`);
    assert.equal(initial.status, 200);
    assert.equal(initial.body.fullName, 'Sarra Trabelsi');
    assert.equal(initial.body.bloodType, null);
    assert.equal(initial.body.dateOfBirth, null);

    const updated = await request(app)
      .put('/api/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({
        fullName: 'Sarra Ben Ali',
        phone: '+216 20 999 888',
        dateOfBirth: '1996-04-12',
        gender: 'FEMALE',
        address: '18 Avenue Habib Bourguiba',
        city: 'Tunis',
        bloodType: 'O+',
        allergies: 'Pénicilline',
        medicalNotes: 'Asthme léger.'
      });
    assert.equal(updated.status, 200);
    assert.equal(updated.body.fullName, 'Sarra Ben Ali');
    assert.equal(updated.body.dateOfBirth, '1996-04-12');
    assert.equal(updated.body.bloodType, 'O+');
    assert.equal(updated.body.city, 'Tunis');

    const invalidUpdate = await request(app)
      .put('/api/profile')
      .set('Authorization', `Bearer ${token}`)
      .send({ fullName: '', dateOfBirth: '2099-01-01', bloodType: 'INVALID' });
    assert.equal(invalidUpdate.status, 400);
    assert.equal(invalidUpdate.body.code, 'VALIDATION_FAILED');
    assert.ok(invalidUpdate.body.fields.fullName);
    assert.ok(invalidUpdate.body.fields.dateOfBirth);
    assert.ok(invalidUpdate.body.fields.bloodType);
  });

  it('POST /api/profile/avatar upload une image via Multer et la sert', async () => {
    const { token } = await registerPatient();
    const pngBytes = Buffer.from(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
      'base64'
    );

    const res = await request(app)
      .post('/api/profile/avatar')
      .set('Authorization', `Bearer ${token}`)
      .attach('avatar', pngBytes, { filename: 'avatar.png', contentType: 'image/png' });

    assert.equal(res.status, 200);
    assert.match(res.body.avatarUrl, /^\/uploads\/.*\.png$/);
  });

  it('rôle RESPONDER interdit sur /api/profile (403)', async () => {
    await User.create({
      fullName: 'Régulation',
      email: 'responder@test.tn',
      passwordHash: await bcrypt.hash('motdepasse123', 10),
      role: 'RESPONDER'
    });

    const login = await request(app)
      .post('/api/auth/login')
      .send({ email: 'responder@test.tn', password: 'motdepasse123' });
    assert.equal(login.status, 200);

    const res = await request(app)
      .get('/api/profile')
      .set('Authorization', `Bearer ${login.body.accessToken}`);
    assert.equal(res.status, 403);
    assert.equal(res.body.code, 'FORBIDDEN');
  });

  it('contacts d\'urgence : unicité du contact principal, tri, ownership et suppression', async () => {
    const { token: ownerToken } = await registerPatient({ email: 'owner@test.tn' });
    const { token: intruderToken } = await registerPatient({ email: 'intruder@test.tn' });

    const c1 = await request(app)
      .post('/api/emergency-contacts')
      .set('Authorization', `Bearer ${ownerToken}`)
      .send({ fullName: 'Amira Gharbi', relationship: 'Mère', phone: '+216 22 100 200', isPrimary: true });
    assert.equal(c1.status, 201);
    assert.equal(c1.body.isPrimary, true);

    const c2 = await request(app)
      .post('/api/emergency-contacts')
      .set('Authorization', `Bearer ${ownerToken}`)
      .send({ fullName: 'Karim Gharbi', relationship: 'Frère', phone: '+216 55 300 400', isPrimary: true });
    assert.equal(c2.status, 201);
    assert.equal(c2.body.isPrimary, true);

    const list1 = await request(app)
      .get('/api/emergency-contacts')
      .set('Authorization', `Bearer ${ownerToken}`);
    assert.equal(list1.status, 200);
    assert.equal(list1.body.length, 2);
    assert.equal(list1.body[0].id, c2.body.id);
    assert.equal(list1.body[0].isPrimary, true);
    assert.equal(list1.body[1].id, c1.body.id);
    assert.equal(list1.body[1].isPrimary, false);

    // Bascule c1 en principal via PUT
    const switched = await request(app)
      .put(`/api/emergency-contacts/${c1.body.id}`)
      .set('Authorization', `Bearer ${ownerToken}`)
      .send({ fullName: 'Amira Gharbi', relationship: 'Mère', phone: '+216 22 100 201', isPrimary: true });
    assert.equal(switched.status, 200);
    assert.equal(switched.body.isPrimary, true);

    // Un autre patient ne peut ni modifier ni supprimer
    const forbiddenPut = await request(app)
      .put(`/api/emergency-contacts/${c1.body.id}`)
      .set('Authorization', `Bearer ${intruderToken}`)
      .send({ fullName: 'Piraté', phone: '000', isPrimary: false });
    assert.equal(forbiddenPut.status, 403);

    const forbiddenDel = await request(app)
      .delete(`/api/emergency-contacts/${c1.body.id}`)
      .set('Authorization', `Bearer ${intruderToken}`);
    assert.equal(forbiddenDel.status, 403);

    const del = await request(app)
      .delete(`/api/emergency-contacts/${c2.body.id}`)
      .set('Authorization', `Bearer ${ownerToken}`);
    assert.equal(del.status, 204);
  });
});
