const crypto = require('crypto');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { ApiError } = require('../middlewares/errorHandler');
const { verifyGoogleCredential } = require('../services/googleAuthVerifier');
const { sendPasswordResetEmail } = require('../services/mailerService');

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const DUMMY_HASH = bcrypt.hashSync('timing-equalizer-not-a-password', 10);

function normalizeNullable(value) {
  if (value === undefined || value === null) return null;
  const trimmed = String(value).trim();
  return trimmed.length === 0 ? null : trimmed;
}

function formatUser(user) {
  return {
    id: String(user.id),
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
      subject: String(user.id),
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

    const exists = await User.count({ where: { email: cleanEmail } });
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

    const user = await User.findOne({ where: { email: cleanEmail } });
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

function hashBiometricToken(token) {
  return crypto.createHash('sha256').update(String(token)).digest('hex');
}

function safeHashEquals(leftHex, rightHex) {
  if (!leftHex || !rightHex) return false;
  const a = Buffer.from(leftHex, 'utf8');
  const b = Buffer.from(rightHex, 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

exports.googleLogin = async (req, res, next) => {
  try {
    const { idToken, accessToken } = req.body || {};
    if (!idToken && !accessToken) {
      throw ApiError.validation({ idToken: 'Jeton Google requis.' });
    }

    const googleUser = await verifyGoogleCredential({
      idToken: normalizeNullable(idToken),
      accessToken: normalizeNullable(accessToken)
    });

    let user = await User.findOne({ where: { email: googleUser.email.trim().toLowerCase() } });
    if (!user) {
      const fallbackName = googleUser.email.split('@')[0];
      const cleanName = (googleUser.name && googleUser.name.length >= 2 ? googleUser.name : fallbackName).slice(0, 120);
      user = await User.create({
        fullName: cleanName.length >= 2 ? cleanName : 'Patient Google',
        email: googleUser.email,
        authProvider: 'GOOGLE',
        googleId: googleUser.sub,
        avatarUrl: googleUser.picture,
        role: 'PATIENT',
        isActive: true
      });
    } else {
      if (!user.isActive) {
        throw new ApiError(403, 'ACCOUNT_DISABLED', 'Ce compte est désactivé.');
      }
      let dirty = false;
      if (!user.googleId) {
        user.googleId = googleUser.sub;
        dirty = true;
      }
      if (!user.avatarUrl && googleUser.picture) {
        user.avatarUrl = googleUser.picture;
        dirty = true;
      }
      if (dirty) await user.save();
    }

    return res.status(200).json(issueToken(user));
  } catch (error) {
    return next(error);
  }
};

exports.enrollBiometric = async (req, res, next) => {
  try {
    const token = crypto.randomBytes(32).toString('hex');
    req.user.biometricTokenHash = hashBiometricToken(token);
    await req.user.save();

    return res.status(200).json({
      biometricToken: token,
      user: formatUser(req.user)
    });
  } catch (error) {
    return next(error);
  }
};

exports.revokeBiometric = async (req, res, next) => {
  try {
    req.user.biometricTokenHash = null;
    await req.user.save();
    return res.status(200).json({ enabled: false });
  } catch (error) {
    return next(error);
  }
};

exports.biometricLogin = async (req, res, next) => {
  try {
    const { email, biometricToken } = req.body || {};
    const fields = {};
    const cleanEmail = typeof email === 'string' ? email.trim().toLowerCase() : '';
    const cleanToken = typeof biometricToken === 'string' ? biometricToken.trim() : '';

    if (!cleanEmail || !EMAIL_RE.test(cleanEmail)) {
      fields.email = 'Adresse e-mail invalide.';
    }
    if (!cleanToken || cleanToken.length < 16) {
      fields.biometricToken = 'Jeton biométrique invalide.';
    }
    if (Object.keys(fields).length > 0) {
      throw ApiError.validation(fields);
    }

    const user = await User.findOne({ where: { email: cleanEmail } });
    const candidateHash = hashBiometricToken(cleanToken);
    if (!user || !safeHashEquals(candidateHash, user.biometricTokenHash)) {
      throw new ApiError(401, 'INVALID_CREDENTIALS', 'Session biométrique expirée ou non reconnue.');
    }
    if (!user.isActive) {
      throw new ApiError(403, 'ACCOUNT_DISABLED', 'Ce compte est désactivé.');
    }

    return res.status(200).json(issueToken(user));
  } catch (error) {
    return next(error);
  }
};

exports.forgotPassword = async (req, res, next) => {
  try {
    const cleanEmail = typeof req.body?.email === 'string' ? req.body.email.trim().toLowerCase() : '';
    if (!cleanEmail || !EMAIL_RE.test(cleanEmail)) {
      throw ApiError.validation({ email: 'Adresse e-mail valide requise.' });
    }

    let delivery = { deliveryMode: 'none', previewUrl: null };
    const user = await User.findOne({ where: { email: cleanEmail } });
    if (user && user.isActive) {
      const code = String(crypto.randomInt(100000, 1000000));
      user.resetCodeHash = hashBiometricToken(code);
      user.resetCodeExpiresAt = new Date(Date.now() + 15 * 60 * 1000);
      user.resetCodeAttempts = 0;
      await user.save();

      delivery = await sendPasswordResetEmail({
        to: user.email,
        fullName: user.fullName,
        code
      });
    }

    return res.status(200).json({
      message: 'Si ce compte existe, un code à 6 chiffres a été envoyé par e-mail.',
      deliveryMode: delivery.deliveryMode,
      ...(delivery.previewUrl ? { previewUrl: delivery.previewUrl } : {})
    });
  } catch (error) {
    return next(error);
  }
};

exports.resetPassword = async (req, res, next) => {
  try {
    const { email, code, newPassword } = req.body || {};
    const fields = {};
    const cleanEmail = typeof email === 'string' ? email.trim().toLowerCase() : '';
    const cleanCode = typeof code === 'string' ? code.trim() : '';

    if (!cleanEmail || !EMAIL_RE.test(cleanEmail)) {
      fields.email = 'Adresse e-mail invalide.';
    }
    if (!/^\d{6}$/.test(cleanCode)) {
      fields.code = 'Le code doit contenir 6 chiffres.';
    }
    if (typeof newPassword !== 'string' || newPassword.length < 8 || newPassword.length > 72) {
      fields.newPassword = 'Le nouveau mot de passe doit contenir entre 8 et 72 caractères.';
    }
    if (Object.keys(fields).length > 0) {
      throw ApiError.validation(fields);
    }

    const user = await User.findOne({ where: { email: cleanEmail } });
    if (!user || !user.resetCodeHash || !user.resetCodeExpiresAt || user.resetCodeExpiresAt < new Date()) {
      throw new ApiError(400, 'INVALID_RESET_CODE', 'Code de réinitialisation invalide ou expiré.');
    }

    user.resetCodeAttempts = (user.resetCodeAttempts || 0) + 1;
    if (user.resetCodeAttempts > 5) {
      user.resetCodeHash = null;
      user.resetCodeExpiresAt = null;
      await user.save();
      throw new ApiError(429, 'TOO_MANY_ATTEMPTS', 'Trop de tentatives. Demandez un nouveau code.');
    }

    if (!safeHashEquals(hashBiometricToken(cleanCode), user.resetCodeHash)) {
      await user.save();
      throw new ApiError(400, 'INVALID_RESET_CODE', 'Code de réinitialisation incorrect.');
    }

    user.passwordHash = await bcrypt.hash(newPassword, 10);
    user.resetCodeHash = null;
    user.resetCodeExpiresAt = null;
    user.resetCodeAttempts = 0;
    await user.save();

    return res.status(200).json({ message: 'Mot de passe réinitialisé avec succès.' });
  } catch (error) {
    return next(error);
  }
};

exports.me = async (req, res) => {
  return res.status(200).json(formatUser(req.user));
};
