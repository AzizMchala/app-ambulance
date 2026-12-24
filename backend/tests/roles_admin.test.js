const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-only-secret-key-min-32-characters-long-2026';

const app = require('../app');
const User = require('../models/User');
const {
  ensureDefaultAdmin,
  DEFAULT_ADMIN_EMAIL,
  DEFAULT_ADMIN_PASSWORD
} = require('../services/seedAdmin');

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
  await User.deleteMany({});
});

describe('Rôles, Admin & Limites Client/Staff (E3/E6)', () => {
  it('inscription publique force toujours PATIENT même si role=ADMIN ou PARAMEDIC est envoyé', async () => {
    const res = await request(app)
      .post('/api/auth/register')
      .send({
        fullName: 'Client Curieux',
        email: 'curieux@test.tn',
        password: 'motdepasse123',
        role: 'ADMIN'
      });

    assert.equal(res.status, 201);
    assert.equal(res.body.user.role, 'PATIENT');

    const patientToken = res.body.accessToken;

    // Un client PATIENT est bloqué (403) sur Admin, E3 (ambulances) et E6 (missions).
    const adminList = await request(app)
      .get('/api/admin/staff')
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(adminList.status, 403);
    assert.equal(adminList.body.code, 'FORBIDDEN');

    const amb = await request(app)
      .get('/api/ambulances')
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(amb.status, 403);

    const missions = await request(app)
      .get('/api/missions')
      .set('Authorization', `Bearer ${patientToken}`);
    assert.equal(missions.status, 403);
  });

  it('seed Admin permet de se connecter, créer un Staff PARAMEDIC, le désactiver et tester ses limites', async () => {
    await ensureDefaultAdmin();
    await ensureDefaultAdmin(); // idempotent

    const adminLogin = await request(app)
      .post('/api/auth/login')
      .send({ email: DEFAULT_ADMIN_EMAIL, password: DEFAULT_ADMIN_PASSWORD });
    assert.equal(adminLogin.status, 200);
    assert.equal(adminLogin.body.user.role, 'ADMIN');

    const adminToken = adminLogin.body.accessToken;

    // L'Admin crée un compte employé PARAMEDIC.
    const created = await request(app)
      .post('/api/admin/staff')
      .set('Authorization', `Bearer ${adminToken}`)
      .send({
        fullName: 'Karim Ambulancier',
        email: 'karim.staff@najdalerte.tn',
        phone: '+216 22 444 555',
        password: 'StaffPassword2026',
        role: 'PARAMEDIC'
      });

    assert.equal(created.status, 201);
    assert.equal(created.body.role, 'PARAMEDIC');
    assert.equal(created.body.isActive, true);

    const listRes = await request(app)
      .get('/api/admin/staff')
      .set('Authorization', `Bearer ${adminToken}`);
    assert.equal(listRes.status, 200);
    assert.equal(listRes.body.length, 1);

    // L'employé se connecte sur le même endpoint /api/auth/login.
    const staffLogin = await request(app)
      .post('/api/auth/login')
      .send({ email: 'karim.staff@najdalerte.tn', password: 'StaffPassword2026' });
    assert.equal(staffLogin.status, 200);
    assert.equal(staffLogin.body.user.role, 'PARAMEDIC');

    const staffToken = staffLogin.body.accessToken;

    // Le Staff accède à E3 et E6, mais pas à /api/profile (PATIENT) ni à /api/admin/staff (ADMIN).
    const e3 = await request(app).get('/api/ambulances').set('Authorization', `Bearer ${staffToken}`);
    assert.equal(e3.status, 200);
    assert.equal(e3.body.module, 'E3');

    const e6 = await request(app).get('/api/missions').set('Authorization', `Bearer ${staffToken}`);
    assert.equal(e6.status, 200);
    assert.equal(e6.body.module, 'E6');

    const prof = await request(app).get('/api/profile').set('Authorization', `Bearer ${staffToken}`);
    assert.equal(prof.status, 403);

    const adm = await request(app).get('/api/admin/staff').set('Authorization', `Bearer ${staffToken}`);
    assert.equal(adm.status, 403);

    // L'Admin désactive le compte employé -> sa connexion est refusée (403 ACCOUNT_DISABLED).
    const toggle = await request(app)
      .patch(`/api/admin/staff/${created.body.id}/status`)
      .set('Authorization', `Bearer ${adminToken}`)
      .send({ isActive: false });
    assert.equal(toggle.status, 200);
    assert.equal(toggle.body.isActive, false);

    const blockedLogin = await request(app)
      .post('/api/auth/login')
      .send({ email: 'karim.staff@najdalerte.tn', password: 'StaffPassword2026' });
    assert.equal(blockedLogin.status, 403);
    assert.equal(blockedLogin.body.code, 'ACCOUNT_DISABLED');
  });
});
