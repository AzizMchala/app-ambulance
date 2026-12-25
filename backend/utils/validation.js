const { ApiError } = require('../middlewares/errorHandler');
const { isRecordId } = require('./ids');

/** Lecture d'un corps de requête : accumule les erreurs par champ, puis `done()` les renvoie toutes ensemble. */
class Reader {
  constructor(body) {
    this.body = body && typeof body === 'object' ? body : {};
    this.fields = {};
  }

  fail(key, message) {
    this.fields[key] ??= message;
    return null;
  }

  text(key, { min = 1, max, required = false, message } = {}) {
    const value = this.body[key];
    if (value == null || (typeof value === 'string' && value.trim() === '')) {
      return required ? this.fail(key, message ?? 'Champ obligatoire.') : null;
    }
    if (typeof value !== 'string') return this.fail(key, 'Texte attendu.');
    const clean = value.trim();
    if (clean.length < min) return this.fail(key, message ?? `${min} caractères minimum.`);
    if (clean.length > max) return this.fail(key, `${max} caractères maximum.`);
    return clean;
  }

  oneOf(key, values, { required = false } = {}) {
    const value = this.body[key] ?? null;
    if (value === null && !required) return null;
    return values.includes(value) ? value : this.fail(key, 'Valeur invalide.');
  }

  id(key, { required = false } = {}) {
    const value = this.body[key] ?? null;
    if ((value === null || value === '') && !required) return null;
    return isRecordId(value) ? Number(value) : this.fail(key, 'Identifiant invalide.');
  }

  number(key, min, max, { integer = false } = {}) {
    const value = this.body[key] ?? null;
    if (value === null) return null;
    const valid = typeof value === 'number' && value >= min && value <= max && (!integer || Number.isInteger(value));
    return valid ? value : this.fail(key, `Valeur attendue entre ${min} et ${max}.`);
  }

  boolean(key, { required = false } = {}) {
    const value = this.body[key] ?? null;
    if (value === null && !required) return null;
    return typeof value === 'boolean' ? value : this.fail(key, 'Vrai ou faux attendu.');
  }

  /** Instant ISO 8601 avec fuseau : sans lui, l'heure serait interprétée différemment selon le serveur. */
  instant(key) {
    const value = this.body[key] ?? null;
    if (value === null) return null;
    const valid = typeof value === 'string' && /(Z|[+-]\d{2}:\d{2})$/.test(value) && !Number.isNaN(Date.parse(value));
    return valid ? new Date(value) : this.fail(key, 'Date et heure invalides.');
  }

  day(key, { required = false } = {}) {
    const value = this.body[key] ?? null;
    if (value === null && !required) return null;
    return isDay(value) ? value : this.fail(key, 'Date invalide (AAAA-MM-JJ).');
  }

  done() {
    if (Object.keys(this.fields).length > 0) throw ApiError.validation(this.fields);
  }
}

function isDay(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const date = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().startsWith(value);
}

module.exports = { Reader, isDay };
