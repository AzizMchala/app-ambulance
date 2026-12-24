require('dotenv').config();

const fs = require('fs');
const path = require('path');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('./app');

const PORT = process.env.PORT || 8082;
const DB_NAME = 'najd_e5_rappels';
const dbPath = path.join(__dirname, '.mongodb-data');

async function start() {
  if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
    console.error('JWT_SECRET doit contenir au moins 32 caractères.');
    process.exit(1);
  }

  fs.mkdirSync(dbPath, { recursive: true });

  console.log('Démarrage de MongoDB local persistant...');
  const mongoServer = await MongoMemoryServer.create({
    instance: { dbPath, dbName: DB_NAME, storageEngine: 'wiredTiger' }
  });

  await mongoose.connect(mongoServer.getUri(DB_NAME));
  console.log('Connecté à MongoDB local avec succès');

  const server = app.listen(PORT, () => {
    console.log(`Serveur démarré sur http://localhost:${PORT}`);
  });

  const shutdown = async () => {
    server.close();
    // Sous Windows, mongod est arrêté brutalement : on écrit d'abord les dernières données sur le disque.
    await mongoose.connection.db.admin().command({ fsync: 1 });
    await mongoose.disconnect();
    await mongoServer.stop({ doCleanup: false });
    process.exit(0);
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

start().catch((err) => {
  console.error('Erreur au démarrage :', err);
  process.exit(1);
});
