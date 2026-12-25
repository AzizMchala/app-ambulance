// Développement sans installation : PostgreSQL embarqué, données conservées dans backend/.data.
require('dotenv').config({ quiet: true });

const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { startEmbeddedPostgres } = require('./embedded-postgres');

const DATA = path.join(__dirname, '..', '.data');
const DATABASE = 'urgences_medicales';

/** Clé de signature propre à ce poste, créée au premier lancement et jamais versionnée. */
function localSecret() {
  const file = path.join(DATA, 'jwt-secret');
  if (!fs.existsSync(file)) fs.writeFileSync(file, crypto.randomBytes(48).toString('hex'), { mode: 0o600 });
  return fs.readFileSync(file, 'utf8').trim();
}

async function main() {
  fs.mkdirSync(DATA, { recursive: true });
  process.env.JWT_SECRET ||= localSecret();

  console.log('Démarrage de PostgreSQL local…');
  const { server, url } = await startEmbeddedPostgres({
    databaseDir: path.join(DATA, 'postgres'),
    persistent: true,
    port: Number(process.env.LOCAL_POSTGRES_PORT) || 55432
  });
  const client = server.getPgClient();
  await client.connect();
  const { rowCount } = await client.query('SELECT 1 FROM pg_database WHERE datname = $1', [DATABASE]);
  await client.end();
  if (!rowCount) await server.createDatabase(DATABASE);
  process.env.DATABASE_URL = url(DATABASE);

  const { startServer } = require('../server');
  const stopServer = await startServer();
  const shutdown = async () => {
    await stopServer();
    await server.stop();
    process.exit(0);
  };
  process.once('SIGINT', shutdown);
  process.once('SIGTERM', shutdown);
}

main().catch((error) => {
  console.error('Démarrage impossible :', error?.message ?? error);
  process.exit(1);
});
