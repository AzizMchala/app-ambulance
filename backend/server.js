require('dotenv').config({ quiet: true });

const { sequelize } = require('./config/database');
const { migrate } = require('./db/migrate');
const app = require('./app');
const { startReminderScheduler } = require('./services/notificationService');
const { ensureDefaultAdmin } = require('./services/seedAdmin');

/** Prépare la base, écoute, et renvoie la fonction d'arrêt propre. */
async function startServer() {
  if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
    throw new Error('JWT_SECRET doit contenir au moins 32 caractères.');
  }
  await sequelize.authenticate();
  await migrate({ log: console.log });
  await ensureDefaultAdmin();

  const port = Number(process.env.PORT) || 8082;
  const server = await new Promise((resolve, reject) => {
    const listening = app.listen(port, (error) => (error ? reject(error) : resolve(listening)));
  });
  console.log(`Serveur démarré sur http://localhost:${port}`);

  const stopScheduler = startReminderScheduler();

  return async () => {
    stopScheduler();
    await new Promise((resolve) => {
      server.close(resolve);
      server.closeIdleConnections();
    });
    await sequelize.close();
  };
}

module.exports = { startServer };

if (require.main === module) {
  startServer()
    .then((stop) => {
      const shutdown = () => stop().then(() => process.exit(0));
      process.once('SIGINT', shutdown);
      process.once('SIGTERM', shutdown);
    })
    .catch((error) => {
      console.error('Démarrage impossible :', error.message);
      process.exit(1);
    });
}
