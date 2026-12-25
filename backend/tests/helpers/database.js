// À charger avant l'application : chaque fichier de test travaille dans sa propre base.
const { Client } = require('pg');

const adminUrl = process.env.TEST_DATABASE_URL;
if (!adminUrl) throw new Error('Lancez les tests avec « npm test ».');

const name = `urgences_test_${process.pid}_${Date.now()}`;
const url = new URL(adminUrl);
url.pathname = `/${name}`;
process.env.DATABASE_URL = url.toString();
process.env.NODE_ENV = 'test';
process.env.JWT_SECRET = 'test-only-secret-key-min-32-characters-long-2026';

const { sequelize } = require('../../config/database');
const { migrate } = require('../../db/migrate');

async function admin(sql) {
  const client = new Client({ connectionString: adminUrl });
  await client.connect();
  try {
    await client.query(sql);
  } finally {
    await client.end();
  }
}

async function startDatabase() {
  await admin(`CREATE DATABASE ${name}`);
  await migrate();
}

/** Vide les données de test. Les établissements et gouvernorats de référence restent en place. */
async function resetDatabase() {
  await sequelize.query('TRUNCATE users, medical_teams, ambulances, crew_members, hospital_blocked_slots RESTART IDENTITY CASCADE');
}

async function stopDatabase() {
  await sequelize.close();
  await admin(`DROP DATABASE IF EXISTS ${name} WITH (FORCE)`);
}

module.exports = { startDatabase, resetDatabase, stopDatabase };
