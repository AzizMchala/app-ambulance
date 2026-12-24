require('dotenv').config();

const mongoose = require('mongoose');
const app = require('./app');
const { ensureDefaultAdmin } = require('./services/seedAdmin');

const PORT = process.env.PORT || 8082;
const MONGO_URI = process.env.MONGO_URI || 'mongodb://127.0.0.1:27017/urgences_medicales';

if (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32) {
  console.error('JWT_SECRET doit contenir au moins 32 caractères.');
  process.exit(1);
}

mongoose
  .connect(MONGO_URI)
  .then(async () => {
    console.log('Connecté à MongoDB avec succès');
    await ensureDefaultAdmin();
    app.listen(PORT, () => {
      console.log(`Serveur démarré sur http://localhost:${PORT}`);
    });
  })
  .catch((err) => {
    console.error('Erreur de connexion MongoDB :', err);
    process.exit(1);
  });
