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

  static conflict(code, message) {
    return new ApiError(409, code, message);
  }
}

function errorHandler(err, req, res, next) {
  if (res.headersSent) {
    return next(err);
  }

  if (err instanceof ApiError) {
    return res.status(err.status).json({
      status: err.status,
      code: err.code,
      message: err.message,
      path: req.originalUrl,
      timestamp: new Date().toISOString(),
      fields: err.fields || {},
      details: err.details || {}
    });
  }

  if (err.name === 'ValidationError') {
    const fields = {};
    for (const [key, val] of Object.entries(err.errors || {})) {
      fields[key] = val.message;
    }
    return res.status(400).json({
      status: 400,
      code: 'VALIDATION_FAILED',
      message: 'Certaines informations sont invalides.',
      path: req.originalUrl,
      timestamp: new Date().toISOString(),
      fields,
      details: {}
    });
  }

  if (err.name === 'CastError') {
    return res.status(400).json({
      status: 400,
      code: 'INVALID_PARAMETER',
      message: 'Identifiant ou paramètre invalide.',
      path: req.originalUrl,
      timestamp: new Date().toISOString(),
      fields: {},
      details: {}
    });
  }

  if (err.code === 11000) {
    return res.status(409).json({
      status: 409,
      code: 'CONFLICT',
      message: 'Conflit de données lors de l\'enregistrement.',
      path: req.originalUrl,
      timestamp: new Date().toISOString(),
      fields: {},
      details: {}
    });
  }

  if (err.name === 'MulterError' || err.code === 'INVALID_FILE_TYPE') {
    return res.status(400).json({
      status: 400,
      code: err.code || 'UPLOAD_ERROR',
      message: err.message || 'Erreur lors du téléversement du fichier.',
      path: req.originalUrl,
      timestamp: new Date().toISOString(),
      fields: {},
      details: {}
    });
  }

  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return res.status(400).json({
      status: 400,
      code: 'MALFORMED_REQUEST',
      message: 'Corps de requête JSON illisible.',
      path: req.originalUrl,
      timestamp: new Date().toISOString(),
      fields: {},
      details: {}
    });
  }

  console.error(`Erreur inattendue sur ${req.originalUrl} :`, err.message);
  return res.status(500).json({
    status: 500,
    code: 'INTERNAL_ERROR',
    message: 'Erreur interne du serveur.',
    path: req.originalUrl,
    timestamp: new Date().toISOString(),
    fields: {},
    details: {}
  });
}

module.exports = { ApiError, errorHandler };
