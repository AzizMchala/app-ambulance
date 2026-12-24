require('dotenv').config();

const fs = require('fs');
const path = require('path');
const mongoose = require('mongoose');
const { MongoMemoryServer } = require('mongodb-memory-server');
const app = require('./app');
const { ensureDefaultAdmin } = require('./services/seedAdmin');

const PORT = process.env.PORT || 8082;
const dbPath = path.join(__dirname, '.mongodb-data');

async function start() {
  if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
    console.error('JWT_SECRET doit contenir au moins 32 caractères.');
    process.exit(1);
  }

  if (!fs.existsSync(dbPath)) {
    fs.mkdirSync(dbPath, { recursive: true });
  }

  console.log('Démarrage de MongoDB local persistant...');
  const mongoServer = await MongoMemoryServer.create({
    instance: {
      dbPath,
      dbName: 'urgences_medicales',
      storageEngine: 'wiredTiger'
    }
  });

  const uri = mongoServer.getUri('urgences_medicales');
  await mongoose.connect(uri);
  console.log('Connecté à MongoDB local avec succès');
  await ensureDefaultAdmin();

  const server = app.listen(PORT, () => {
    console.log(`Serveur démarré sur http://localhost:${PORT}`);
  });

  const shutdown = async () => {
    server.close();
    await mongoose.disconnect();
    await mongoServer.stop();
    process.exit(0);
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

start().catch((err) => {
  console.error('Erreur au démarrage :', err);
  process.exit(1);
});
