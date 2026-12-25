const { ConnectionError } = require('sequelize');

class ApiError extends Error {
  constructor(status, code, message, { fields = {}, details = {} } = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.fields = fields;
    this.details = details;
  }

  static validation(fields, message = 'Certaines informations sont invalides.') {
    return new ApiError(400, 'VALIDATION_FAILED', message, { fields });
  }

  static notFound(code, message) {
    return new ApiError(404, code, message);
  }

  static forbidden(code, message) {
    return new ApiError(403, code, message);
  }

  static conflict(code, message, details = {}) {
    return new ApiError(409, code, message, { details });
  }
}

function send(req, res, status, code, message, fields = {}, details = {}) {
  return res.status(status).json({
    status,
    code,
    message,
    path: req.originalUrl,
    timestamp: new Date().toISOString(),
    fields,
    details
  });
}

function errorHandler(err, req, res, next) {
  if (res.headersSent) {
    return next(err);
  }

  if (err instanceof ApiError) {
    return send(req, res, err.status, err.code, err.message, err.fields || {}, err.details || {});
  }

  if (err.name === 'SequelizeValidationError') {
    const fields = {};
    for (const item of err.errors || []) {
      fields[item.path] = item.message;
    }
    return send(req, res, 400, 'VALIDATION_FAILED', 'Certaines informations sont invalides.', fields);
  }

  // Codes PostgreSQL : https://www.postgresql.org/docs/current/errcodes-appendix.html
  const sqlState = err.original?.code;
  if (['22P02', '22003', '22007', '22008'].includes(sqlState)) {
    return send(req, res, 400, 'INVALID_PARAMETER', 'Identifiant ou paramètre invalide.');
  }
  if (['23505', '23503', '40001', '40P01'].includes(sqlState)) {
    return send(req, res, 409, 'CONFLICT', 'Conflit de données lors de l\'enregistrement.');
  }
  if (['23502', '23514', '22001'].includes(sqlState)) {
    return send(req, res, 400, 'VALIDATION_FAILED', 'Certaines informations sont invalides.');
  }
  if (err instanceof ConnectionError) {
    console.error('Base de données injoignable :', err.message);
    return send(req, res, 503, 'SERVICE_UNAVAILABLE', 'Service momentanément indisponible. Réessayez.');
  }

  if (err.name === 'MulterError' || err.code === 'INVALID_FILE_TYPE') {
    return send(req, res, 400, err.code || 'UPLOAD_ERROR', err.message || 'Erreur lors du téléversement du fichier.');
  }

  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return send(req, res, 400, 'MALFORMED_REQUEST', 'Corps de requête JSON illisible.');
  }

  console.error(`Erreur inattendue sur ${req.originalUrl} :`, err.message);
  return send(req, res, 500, 'INTERNAL_ERROR', 'Erreur interne du serveur.');
}

module.exports = { ApiError, errorHandler };
