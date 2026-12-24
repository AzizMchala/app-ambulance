const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-only-secret-key-min-32-characters-long-2026';

const app = require('../app');
const User = require('../models/User');
const { setGoogleVerifierForTest } = require('../services/googleAuthVerifier');

let mongoServer;

before(async () => {
  mongoServer = await MongoMemoryServer.create();
  await mongoose.connect(mongoServer.getUri());
});

after(async () => {
  setGoogleVerifierForTest(null);
  await mongoose.disconnect();
  if (mongoServer) await mongoServer.stop();
});

beforeEach(async () => {
  setGoogleVerifierForTest(null);
  await User.deleteMany({});
});

describe('Auth Google OAuth & Reconnaissance Faciale (Biométrie)', () => {
  it('POST /api/auth/google crée un compte PATIENT puis conserve le rôle existant', async () => {
    setGoogleVerifierForTest(async ({ idToken }) => {
      assert.equal(idToken, 'valid-google-id-token');
      return {
        sub: 'google-sub-123',
        email: 'sarah.google@test.tn',
        name: 'Sarah Ben Ali',
        picture: 'https://example.com/sarah.png'
      };
    });

    const first = await request(app)
      .post('/api/auth/google')
      .send({ idToken: 'valid-google-id-token' });

    assert.equal(first.status, 200);
    assert.ok(first.body.accessToken);
    assert.equal(first.body.user.role, 'PATIENT');
    assert.equal(first.body.user.email, 'sarah.google@test.tn');

    // Simule un utilisateur promu PARAMEDIC qui se reconnecte via Google.
    await User.updateOne({ email: 'sarah.google@test.tn' }, { $set: { role: 'PARAMEDIC' } });
    const second = await request(app)
      .post('/api/auth/google')
      .send({ idToken: 'valid-google-id-token' });

    assert.equal(second.status, 200);
    assert.equal(second.body.user.role, 'PARAMEDIC');
  });

  it('POST /api/auth/google refuse un jeton absent (400) ou un compte désactivé (403)', async () => {
    const missing = await request(app).post('/api/auth/google').send({});
    assert.equal(missing.status, 400);

    await User.create({
      fullName: 'Bloqué Google',
      email: 'blocked@test.tn',
      role: 'PATIENT',
      authProvider: 'GOOGLE',
      isActive: false
    });
    setGoogleVerifierForTest(async () => ({
      sub: 'google-blocked',
      email: 'blocked@test.tn',
      name: 'Bloqué Google',
      picture: null
    }));

    const blocked = await request(app)
      .post('/api/auth/google')
      .send({ idToken: 'token-blocked' });
    assert.equal(blocked.status, 403);
    assert.equal(blocked.body.code, 'ACCOUNT_DISABLED');
  });

  it('enrôlement, connexion biométrique (visage) et révocation fonctionnent', async () => {
    const reg = await request(app)
      .post('/api/auth/register')
      .send({
        fullName: 'Nour FaceID',
        email: 'nour.face@test.tn',
        password: 'PasswordSolid123!'
      });
    assert.equal(reg.status, 201);
    const jwtToken = reg.body.accessToken;

    const enroll = await request(app)
      .post('/api/auth/biometric/enroll')
      .set('Authorization', `Bearer ${jwtToken}`)
      .send();
    assert.equal(enroll.status, 200);
    assert.ok(enroll.body.biometricToken);

    const bioLogin = await request(app)
      .post('/api/auth/biometric/login')
      .send({
        email: 'nour.face@test.tn',
        biometricToken: enroll.body.biometricToken
      });
    assert.equal(bioLogin.status, 200);
    assert.ok(bioLogin.body.accessToken);
    assert.equal(bioLogin.body.user.email, 'nour.face@test.tn');

    const badBio = await request(app)
      .post('/api/auth/biometric/login')
      .send({
        email: 'nour.face@test.tn',
        biometricToken: 'wrong-biometric-token-123456'
      });
    assert.equal(badBio.status, 401);

    const revoke = await request(app)
      .delete('/api/auth/biometric/enroll')
      .set('Authorization', `Bearer ${jwtToken}`);
    assert.equal(revoke.status, 200);
    assert.equal(revoke.body.enabled, false);

    const afterRevoke = await request(app)
      .post('/api/auth/biometric/login')
      .send({
        email: 'nour.face@test.tn',
        biometricToken: enroll.body.biometricToken
      });
    assert.equal(afterRevoke.status, 401);
  });
});
