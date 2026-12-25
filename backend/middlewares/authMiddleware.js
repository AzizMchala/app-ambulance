const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { isRecordId } = require('../utils/ids');

function sendAuthError(res, req, status, code, message) {
  return res.status(status).json({
    status,
    code,
    message,
    path: req.originalUrl,
    timestamp: new Date().toISOString(),
    fields: {},
    details: {}
  });
}

exports.requireAuth = async (req, res, next) => {
  try {
    const header = req.headers.authorization || '';
    if (!header.startsWith('Bearer ')) {
      return sendAuthError(res, req, 401, 'UNAUTHENTICATED', 'Authentification requise.');
    }

    const token = header.slice(7).trim();
    const secret = process.env.JWT_SECRET;
    if (!secret || secret.length < 32) {
      throw new Error('JWT_SECRET invalide ou non configuré (32 caractères minimum).');
    }

    const payload = jwt.verify(token, secret, { algorithms: ['HS256'] });
    const user = isRecordId(payload.sub) ? await User.findByPk(payload.sub) : null;
    if (!user || !user.isActive) {
      return sendAuthError(res, req, 401, 'UNAUTHENTICATED', 'Session invalide ou compte inactif.');
    }

    req.user = user;
    next();
  } catch (err) {
    if (err.name === 'JsonWebTokenError' || err.name === 'TokenExpiredError') {
      return sendAuthError(res, req, 401, 'UNAUTHENTICATED', 'Jeton invalide ou expiré.');
    }
    next(err);
  }
};

exports.optionalAuth = async (req, res, next) => {
  try {
    const header = req.headers.authorization || '';
    if (!header.startsWith('Bearer ')) {
      return next();
    }
    const token = header.slice(7).trim();
    const secret = process.env.JWT_SECRET;
    if (!token || !secret || secret.length < 32) {
      return next();
    }
    const payload = jwt.verify(token, secret, { algorithms: ['HS256'] });
    const user = isRecordId(payload.sub) ? await User.findByPk(payload.sub) : null;
    if (user && user.isActive) {
      req.user = user;
    }
    return next();
  } catch (_) {
    return next();
  }
};

exports.requireRole = (...allowedRoles) => (req, res, next) => {
  if (!req.user) {
    return sendAuthError(res, req, 401, 'UNAUTHENTICATED', 'Authentification requise.');
  }
  if (!allowedRoles.includes(req.user.role)) {
    return sendAuthError(res, req, 403, 'FORBIDDEN', 'Accès refusé.');
  }
  next();
};
