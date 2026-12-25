// Jeu de démonstration : passe par l'API, comme l'application. À lancer après « npm run dev:local ».
// Les comptes et leur mot de passe commun, tiré au sort, sont écrits dans .data/demo.json (jamais versionné).
require('dotenv').config({ quiet: true });

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const API = `http://127.0.0.1:${process.env.PORT || 8082}`;
const OUTPUT = path.join(__dirname, '..', '.data', 'demo.json');
const ADMIN = {
  email: process.env.DEFAULT_ADMIN_EMAIL || 'admin@najdalerte.tn',
  password: process.env.DEFAULT_ADMIN_PASSWORD || require('../services/seedAdmin').DEFAULT_ADMIN_PASSWORD
};

const client = (token) => async (method, url, body) => {
  const response = await fetch(API + url, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token && { Authorization: `Bearer ${token}` }) },
    body: body && JSON.stringify(body)
  });
  const text = await response.text();
  if (!response.ok) throw new Error(`${method} ${url} : ${response.status} ${text}`);
  return text ? JSON.parse(text) : null;
};

async function login(credentials) {
  return client((await client()('POST', '/api/auth/login', credentials)).accessToken);
}

/** Prochain jour ouvré à au moins `days` jours. */
function workday(days) {
  const date = new Date(Date.now() + days * 86_400_000);
  while ([0, 6].includes(date.getUTCDay())) date.setUTCDate(date.getUTCDate() + 1);
  return date.toISOString().slice(0, 10);
}

async function main() {
  if (process.env.NODE_ENV === 'production') throw new Error('réservé au développement.');
  if (fs.existsSync(OUTPUT)) throw new Error(`déjà créé, comptes dans ${OUTPUT}`);

  const password = crypto.randomBytes(9).toString('base64url');
  const emails = { patient: 'patient@demo.tn', hopital: 'hopital@demo.tn', ambulancier: 'ambulancier@demo.tn' };
  const admin = await login(ADMIN);

  await admin('POST', '/api/admin/staff', { fullName: 'Salma Jebali', email: emails.hopital, password, role: 'RESPONDER' });
  const driver = await admin('POST', '/api/admin/staff', {
    fullName: 'Karim Trabelsi', email: emails.ambulancier, password, role: 'PARAMEDIC'
  });
  await client()('POST', '/api/auth/register', { fullName: 'Leïla Mansour', email: emails.patient, password });

  // E3 : parc
  const profile = await admin('POST', '/api/fleet/profile', { userId: Number(driver.id), professionalId: 'AMB-014' });
  await admin('POST', '/api/fleet/approve', { id: profile.id, version: 0, approved: true });
  const vehicle = await admin('POST', '/api/fleet/vehicle', {
    registration: '214 TU 5821', label: 'Unité Tunis 1', vehicleType: 'MEDICALIZED', governorate: 'Tunis', userId: Number(driver.id)
  });
  await admin('POST', '/api/fleet/vehicle', {
    registration: '198 TU 4407', label: 'Unité Ariana 2', vehicleType: 'BASIC', governorate: 'Ariana'
  });

  // E6 : équipage
  const hospital = await login({ email: emails.hopital, password });
  const members = [];
  for (const [firstName, lastName, role] of [['Sonia', 'Gharbi', 'INFIRMIER'], ['Ali', 'Ben Romdhane', 'MEDECIN']]) {
    members.push(await hospital('POST', '/api/crew-members', { firstName, lastName, role, phone: '+216 22 333 444' }));
  }
  await hospital('POST', `/api/ambulances/${vehicle.id}/crew`, { memberIds: members.map((m) => m.id) });

  // E1, E5, E4 : patient
  const patient = await login({ email: emails.patient, password });
  await patient('PUT', '/api/profile', {
    fullName: 'Leïla Mansour', phone: '+216 20 999 888', dateOfBirth: '1996-04-12', gender: 'FEMALE',
    address: '18 avenue de la Liberté', city: 'Tunis', bloodType: 'O+', allergies: ['Pénicilline']
  });
  await patient('POST', '/api/emergency-contacts', {
    fullName: 'Amira Mansour', relationship: 'Mère', phone: '+216 22 100 200', isPrimary: true
  });
  await patient('POST', '/api/reminders', {
    medicationName: 'Ventoline', dosage: '2 bouffées', scheduleTime: '08:00', instructions: 'Avant le petit-déjeuner'
  });
  await patient('POST', '/api/reminders', {
    medicationName: 'Vitamine D', dosage: '1 ampoule', scheduleTime: '20:30', instructions: 'Pendant le repas'
  });
  const book = (days, timeSlot, reason) => patient('POST', '/api/appointments', {
    hospitalId: 1, department: 'Cardiologie', appointmentDate: workday(days), timeSlot, reason
  });
  const visit = await book(5, '09:00 - 09:30', 'Contrôle annuel');
  await hospital('POST', `/api/responder/appointments/${visit.id}/decision`, { status: 'CONFIRMED' });
  await book(12, '10:00 - 10:30', 'Résultats d’analyses');

  // E2, E3 : une alerte acceptée, l'ambulance est en route.
  const sos = await patient('POST', '/api/sos', {
    clientRequestId: crypto.randomUUID(), locationSource: 'GPS', latitude: 36.8065, longitude: 10.1815,
    locationAccuracy: 12, locationCapturedAt: new Date().toISOString(), address: 'Devant la pharmacie'
  });
  await hospital('PATCH', `/api/responder/sos/${sos.id}/status`, { status: 'ACCEPTED', message: 'Une ambulance arrive.' });
  const { vehicles } = await hospital('GET', '/api/fleet');
  const { version } = vehicles.find((v) => v.id === vehicle.id);
  const mission = await hospital('POST', '/api/fleet/reserve', { id: vehicle.id, version, sosId: sos.id });
  const crew = await login({ email: emails.ambulancier, password });
  await crew('POST', '/api/fleet/advance', { id: mission.id, version: 0, status: 'EN_ROUTE' });

  fs.writeFileSync(OUTPUT, JSON.stringify({ password, ...emails }, null, 2), { mode: 0o600 });
  console.log(`Démonstration prête. Comptes : ${OUTPUT}`);
}

main().catch((error) => {
  console.error('Démonstration impossible :', error.message);
  process.exit(1);
});
