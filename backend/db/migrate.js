const fs = require('fs');
const path = require('path');
const { sequelize } = require('../config/database');

const DIR = path.join(__dirname, 'migrations');
const LOCK = 7_318_200;

/** Exécute, dans l'ordre et une seule fois, les fichiers SQL de db/migrations. */
async function migrate({ log = () => {} } = {}) {
  const files = fs.readdirSync(DIR).filter((name) => name.endsWith('.sql')).sort();
  await sequelize.transaction(async (transaction) => {
    // Deux serveurs démarrés en même temps ne migrent pas la base en double.
    await sequelize.query(`SELECT pg_advisory_xact_lock(${LOCK})`, { transaction });
    await sequelize.query(
      'CREATE TABLE IF NOT EXISTS schema_migrations (name VARCHAR(120) PRIMARY KEY, applied_at TIMESTAMPTZ NOT NULL DEFAULT now())',
      { transaction }
    );
    const [applied] = await sequelize.query('SELECT name FROM schema_migrations', { transaction });
    const done = new Set(applied.map((entry) => entry.name));
    for (const name of files.filter((file) => !done.has(file))) {
      await sequelize.query(fs.readFileSync(path.join(DIR, name), 'utf8'), { transaction, raw: true });
      await sequelize.query('INSERT INTO schema_migrations(name) VALUES ($1)', { bind: [name], transaction });
      log(`Migration appliquée : ${name}`);
    }
  });
}

module.exports = { migrate };

if (require.main === module) {
  require('dotenv').config();
  migrate({ log: console.log })
    .then(() => sequelize.close())
    .catch((error) => {
      console.error('Migration impossible :', error.message);
      process.exit(1);
    });
}
