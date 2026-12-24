const { describe, it, before, after } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-only-secret-key-min-32-characters-long-2026';

const app = require('../app');

let mongoServer;

before(async () => {
  mongoServer = await MongoMemoryServer.create();
  await mongoose.connect(mongoServer.getUri());
});

after(async () => {
  await mongoose.disconnect();
  if (mongoServer) await mongoServer.stop();
});

const account = { fullName: 'Patient Test', email: 'patient@test.tn', password: 'motdepasse123' };

describe('Connexion de l\'application E5', () => {
  it('inscription, connexion et /api/auth/me', async () => {
    const created = await request(app).post('/api/auth/register').send({ ...account, role: 'ADMIN' });
    assert.equal(created.status, 201);
    assert.equal(created.body.user.role, 'PATIENT');

    const login = await request(app).post('/api/auth/login').send(account);
    assert.equal(login.status, 200);
    const me = await request(app).get('/api/auth/me').set('Authorization', `Bearer ${login.body.accessToken}`);
    assert.equal(me.status, 200);
    assert.equal(me.body.email, account.email);
    assert.equal(me.body.passwordHash, undefined);
  });

  it('refuse un e-mail déjà pris (409), un mauvais mot de passe (401) et des champs invalides (400)', async () => {
    assert.equal((await request(app).post('/api/auth/register').send(account)).status, 409);
    assert.equal((await request(app).post('/api/auth/login').send({ ...account, password: 'faux' })).status, 401);
    const invalid = await request(app).post('/api/auth/register').send({ fullName: 'A', email: 'x', password: '1' });
    assert.equal(invalid.status, 400);
    assert.deepEqual(Object.keys(invalid.body.fields).sort(), ['email', 'fullName', 'password']);
  });
});
