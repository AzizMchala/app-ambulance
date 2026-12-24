const { describe, it, before, after, beforeEach } = require('node:test');
const assert = require('node:assert/strict');
const request = require('supertest');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');

process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-only-secret-key-min-32-characters-long-2026';

const app = require('../app');
const User = require('../models/User');
const { setMailerForTest } = require('../services/mailerService');

let mongoServer;

before(async () => {
  mongoServer = await MongoMemoryServer.create();
  await mongoose.connect(mongoServer.getUri());
});

after(async () => {
  setMailerForTest(null);
  await mongoose.disconnect();
  if (mongoServer) await mongoServer.stop();
});

beforeEach(async () => {
  setMailerForTest(null);
  await User.deleteMany({});
});

describe('Mot de passe oublié & réinitialisation par e-mail', () => {
  it('envoie un code 6 chiffres par e-mail et permet de réinitialiser le mot de passe', async () => {
    await request(app)
      .post('/api/auth/register')
      .send({
        fullName: 'Sami Reset',
        email: 'sami.reset@test.tn',
        password: 'OldPassword123!'
      });

    let sentCode = null;
    let sentTo = null;
    setMailerForTest(async ({ to, code }) => {
      sentTo = to;
      sentCode = code;
      return { deliveryMode: 'smtp', previewUrl: null };
    });

    const forgot = await request(app)
      .post('/api/auth/forgot-password')
      .send({ email: 'sami.reset@test.tn' });

    assert.equal(forgot.status, 200);
    assert.equal(sentTo, 'sami.reset@test.tn');
    assert.match(sentCode, /^\d{6}$/);

    // Mauvais code refusé (400)
    const wrongCode = await request(app)
      .post('/api/auth/reset-password')
      .send({
        email: 'sami.reset@test.tn',
        code: '000000',
        newPassword: 'NewPassword2026!'
      });
    assert.equal(wrongCode.status, 400);

    // Bon code met à jour le mot de passe
    const reset = await request(app)
      .post('/api/auth/reset-password')
      .send({
        email: 'sami.reset@test.tn',
        code: sentCode,
        newPassword: 'NewPassword2026!'
      });
    assert.equal(reset.status, 200);

    // Connexion avec l'ancien mot de passe refusée, nouveau mot de passe accepté
    const oldLogin = await request(app)
      .post('/api/auth/login')
      .send({ email: 'sami.reset@test.tn', password: 'OldPassword123!' });
    assert.equal(oldLogin.status, 401);

    const newLogin = await request(app)
      .post('/api/auth/login')
      .send({ email: 'sami.reset@test.tn', password: 'NewPassword2026!' });
    assert.equal(newLogin.status, 200);
    assert.ok(newLogin.body.accessToken);
  });
});
