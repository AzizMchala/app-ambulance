const { ApiError } = require('./errorHandler');
const { isRecordId } = require('../utils/ids');

/** À brancher avec router.param : refuse un identifiant mal formé avant toute requête SQL. */
module.exports = (req, res, next, value) =>
  next(isRecordId(value) ? undefined : new ApiError(400, 'INVALID_PARAMETER', 'Identifiant ou paramètre invalide.'));
