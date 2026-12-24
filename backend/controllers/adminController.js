const bcrypt = require('bcryptjs');
const User = require('../models/User');
const { ApiError } = require('../middlewares/errorHandler');

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const STAFF_ROLES = ['RESPONDER', 'PARAMEDIC'];

function normalizeNullable(value) {
  if (value === undefined || value === null) return null;
  const trimmed = String(value).trim();
  return trimmed.length === 0 ? null : trimmed;
}

function formatStaff(user) {
  return {
    id: String(user._id),
    fullName: user.fullName,
    email: user.email,
    phone: user.phone ?? null,
    role: user.role,
    isActive: user.isActive,
    createdAt: user.createdAt ? user.createdAt.toISOString() : null
  };
}

exports.listStaff = async (req, res, next) => {
  try {
    const staff = await User.find({ role: { $in: STAFF_ROLES } }).sort({ createdAt: -1 });
    return res.status(200).json(staff.map(formatStaff));
  } catch (error) {
    return next(error);
  }
};

exports.createStaff = async (req, res, next) => {
  try {
    const { fullName, email, phone, password, role } = req.body || {};
    const fields = {};

    const cleanName = typeof fullName === 'string' ? fullName.trim() : '';
    if (cleanName.length < 2 || cleanName.length > 120) {
      fields.fullName = 'Le nom complet doit contenir entre 2 et 120 caractères.';
    }

    const cleanEmail = typeof email === 'string' ? email.trim().toLowerCase() : '';
    if (!cleanEmail || !EMAIL_RE.test(cleanEmail) || cleanEmail.length > 190) {
      fields.email = 'Adresse e-mail invalide.';
    }

    const cleanPhone = normalizeNullable(phone);
    if (cleanPhone !== null && cleanPhone.length > 30) {
      fields.phone = 'Le téléphone ne peut pas dépasser 30 caractères.';
    }

    if (typeof password !== 'string' || password.length < 8 || password.length > 72) {
      fields.password = 'Le mot de passe doit contenir entre 8 et 72 caractères.';
    }

    const cleanRole = typeof role === 'string' ? role.trim().toUpperCase() : 'PARAMEDIC';
    if (!STAFF_ROLES.includes(cleanRole)) {
      fields.role = 'Rôle employé invalide (RESPONDER ou PARAMEDIC uniquement).';
    }

    if (Object.keys(fields).length > 0) {
      throw ApiError.validation(fields);
    }

    const exists = await User.exists({ email: cleanEmail });
    if (exists) {
      throw ApiError.conflict('EMAIL_TAKEN', 'Cette adresse e-mail est déjà utilisée.');
    }

    const passwordHash = await bcrypt.hash(password, 10);
    const created = await User.create({
      fullName: cleanName,
      email: cleanEmail,
      phone: cleanPhone,
      passwordHash,
      role: cleanRole,
      isActive: true
    });

    return res.status(201).json(formatStaff(created));
  } catch (error) {
    return next(error);
  }
};

exports.updateStaffStatus = async (req, res, next) => {
  try {
    const { isActive } = req.body || {};
    if (typeof isActive !== 'boolean') {
      throw ApiError.validation({ isActive: 'Le statut actif doit être un booléen.' });
    }

    const staff = await User.findOne({ _id: req.params.id, role: { $in: STAFF_ROLES } });
    if (!staff) {
      throw ApiError.notFound('STAFF_NOT_FOUND', 'Compte employé introuvable.');
    }

    staff.isActive = isActive;
    await staff.save();

    return res.status(200).json(formatStaff(staff));
  } catch (error) {
    return next(error);
  }
};
