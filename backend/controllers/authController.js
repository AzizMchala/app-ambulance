const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { ApiError } = require('../middlewares/errorHandler');

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const DUMMY_HASH = bcrypt.hashSync('timing-equalizer-not-a-password', 10);

function normalizeNullable(value) {
  if (value === undefined || value === null) return null;
  const trimmed = String(value).trim();
  return trimmed.length === 0 ? null : trimmed;
}

function formatUser(user) {
  return {
    id: String(user._id),
    fullName: user.fullName,
    email: user.email,
    phone: user.phone ?? null,
    avatarUrl: user.avatarUrl ?? null,
    role: user.role
  };
}

function issueToken(user) {
  const secret = process.env.JWT_SECRET;
  if (!secret || secret.length < 32) {
    throw new Error('JWT_SECRET doit contenir au moins 32 caractères.');
  }
  const expiresIn = process.env.JWT_EXPIRES_IN || '12h';
  const token = jwt.sign(
    { roles: [user.role] },
    secret,
    {
      algorithm: 'HS256',
      issuer: 'urgences-api',
      subject: String(user._id),
      expiresIn
    }
  );
  const decoded = jwt.decode(token);
  const expiresAt = decoded && decoded.exp
    ? new Date(decoded.exp * 1000).toISOString()
    : new Date(Date.now() + 12 * 3600 * 1000).toISOString();

  return {
    accessToken: token,
    tokenType: 'Bearer',
    expiresAt,
    user: formatUser(user)
  };
}

exports.register = async (req, res, next) => {
  try {
    const { fullName, email, phone, password } = req.body || {};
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

    if (Object.keys(fields).length > 0) {
      throw ApiError.validation(fields);
    }

    const exists = await User.exists({ email: cleanEmail });
    if (exists) {
      throw ApiError.conflict('EMAIL_TAKEN', 'Cette adresse e-mail est déjà utilisée.');
    }

    const passwordHash = await bcrypt.hash(password, 10);
    const user = await User.create({
      fullName: cleanName,
      email: cleanEmail,
      phone: cleanPhone,
      passwordHash,
      role: 'PATIENT',
      isActive: true
    });

    return res.status(201).json(issueToken(user));
  } catch (error) {
    return next(error);
  }
};

exports.login = async (req, res, next) => {
  try {
    const { email, password } = req.body || {};
    const fields = {};
    const cleanEmail = typeof email === 'string' ? email.trim().toLowerCase() : '';
    if (!cleanEmail || !EMAIL_RE.test(cleanEmail)) {
      fields.email = 'Adresse e-mail invalide.';
    }
    if (typeof password !== 'string' || password.length === 0) {
      fields.password = 'Mot de passe obligatoire.';
    }
    if (Object.keys(fields).length > 0) {
      throw ApiError.validation(fields);
    }

    const user = await User.findOne({ email: cleanEmail });
    const hasHash = Boolean(user && user.passwordHash);
    const ok = await bcrypt.compare(password, hasHash ? user.passwordHash : DUMMY_HASH);
    if (!user || !hasHash || !ok) {
      throw new ApiError(401, 'INVALID_CREDENTIALS', 'E-mail ou mot de passe incorrect.');
    }
    if (!user.isActive) {
      throw new ApiError(403, 'ACCOUNT_DISABLED', 'Ce compte est désactivé.');
    }

    return res.status(200).json(issueToken(user));
  } catch (error) {
    return next(error);
  }
};

exports.me = async (req, res) => {
  return res.status(200).json(formatUser(req.user));
};
