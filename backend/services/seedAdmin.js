const bcrypt = require('bcryptjs');
const User = require('../models/User');

const DEFAULT_ADMIN_EMAIL = (process.env.DEFAULT_ADMIN_EMAIL || 'admin@najdalerte.tn').trim().toLowerCase();
const DEFAULT_ADMIN_PASSWORD = process.env.DEFAULT_ADMIN_PASSWORD || 'AdminNajd2026!';
const DEFAULT_ADMIN_NAME = process.env.DEFAULT_ADMIN_NAME || "Administrateur NAJD'ALERTE";

/**
 * Crée un compte ADMIN par défaut de façon idempotente s'il n'en existe aucun.
 */
async function ensureDefaultAdmin() {
  const existingAdmin = await User.findOne({ where: { role: 'ADMIN' } });
  if (existingAdmin) {
    return existingAdmin;
  }

  // Le mot de passe par défaut est public (dépôt Git) : jamais sur un serveur en production.
  if (process.env.NODE_ENV === 'production' && !process.env.DEFAULT_ADMIN_PASSWORD) {
    throw new Error('Définissez DEFAULT_ADMIN_PASSWORD pour créer le premier administrateur.');
  }

  const existingByEmail = await User.findOne({ where: { email: DEFAULT_ADMIN_EMAIL } });
  if (existingByEmail) {
    existingByEmail.role = 'ADMIN';
    existingByEmail.isActive = true;
    await existingByEmail.save();
    return existingByEmail;
  }

  const passwordHash = await bcrypt.hash(DEFAULT_ADMIN_PASSWORD, 10);
  const created = await User.create({
    fullName: DEFAULT_ADMIN_NAME,
    email: DEFAULT_ADMIN_EMAIL,
    passwordHash,
    role: 'ADMIN',
    isActive: true
  });
  console.log(`Compte Admin par défaut créé : ${DEFAULT_ADMIN_EMAIL}`);
  return created;
}

module.exports = {
  ensureDefaultAdmin,
  DEFAULT_ADMIN_EMAIL,
  DEFAULT_ADMIN_PASSWORD
};
