const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** Identifiant de ligne PostgreSQL (BIGINT positif, sûr en nombre JavaScript). */
const isRecordId = (value) => /^[1-9]\d{0,15}$/.test(String(value));
const isUuid = (value) => typeof value === 'string' && UUID_RE.test(value);

module.exports = { isRecordId, isUuid };
