const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const jwt = require('jsonwebtoken');
const request = require('supertest');
const app = require('../../app');
const User = require('../../models/User');

/** Compte de test avec son jeton : `actor.get('/api/…')`, `actor.post('/api/…', corps)`. */
async function createActor(role = 'PATIENT', fullName = `Compte ${role}`) {
  const user = await User.create({ fullName, email: `${crypto.randomUUID()}@test.tn`, role, passwordHash: 'x' });
  const token = jwt.sign({ roles: [role] }, process.env.JWT_SECRET, {
    algorithm: 'HS256', issuer: 'urgences-api', subject: String(user.id), expiresIn: '1h'
  });
  const call = (method) => (path, body) => {
    const req = request(app)[method](path).set('Authorization', `Bearer ${token}`);
    return body === undefined ? req : req.send(body);
  };
  return { id: user.id, user, get: call('get'), post: call('post'), put: call('put'), patch: call('patch'), delete: call('delete') };
}

function expectError(res, status, code) {
  assert.equal(res.status, status, JSON.stringify(res.body));
  assert.equal(res.body.code, code);
}

const gps = (overrides = {}) => ({
  clientRequestId: crypto.randomUUID(),
  locationSource: 'GPS',
  latitude: 36.8065,
  longitude: 10.1815,
  locationAccuracy: 12,
  locationCapturedAt: new Date().toISOString(),
  ...overrides
});

async function sendSos(patient, overrides) {
  const res = await patient.post('/api/sos', gps(overrides));
  assert.equal(res.status, 201, JSON.stringify(res.body));
  return res.body;
}

module.exports = { createActor, expectError, gps, sendSos };
