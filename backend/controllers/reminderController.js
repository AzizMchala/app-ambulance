const { sequelize } = require('../config/database');
const MedicationReminder = require('../models/MedicationReminder');
const { ApiError } = require('../middlewares/errorHandler');
const { isRecordId } = require('../utils/ids');

const { FREQUENCIES, TIME_RE, DATE_RE, MedicationIntake } = MedicationReminder;
const WITH_HISTORY = {
  include: [{ model: MedicationIntake, as: 'takenHistory' }]
};
const BY_INTAKE = [{ model: MedicationIntake, as: 'takenHistory' }, 'takenAt', 'ASC'];
const SNOOZE_MINUTES = 10;
const MAX_TREATMENT_DAYS = 365;
const DAY_MS = 24 * 60 * 60 * 1000;

function cleanText(value) {
  return typeof value === 'string' ? value.trim() : '';
}

function toIso(date) {
  return date ? date.toISOString() : null;
}

function formatReminder(reminder) {
  return {
    id: String(reminder.id),
    medicationName: reminder.medicationName,
    dosage: reminder.dosage,
    scheduleTime: reminder.scheduleTime,
    frequency: reminder.frequency,
    daysOfWeek: [...reminder.daysOfWeek],
    startDate: reminder.startDate ?? null,
    endDate: reminder.endDate ?? null,
    instructions: reminder.instructions ?? null,
    isActive: reminder.isActive,
    snoozeGestureEnabled: reminder.snoozeGestureEnabled,
    snoozedUntil: toIso(reminder.snoozedUntil),
    lastTakenAt: toIso(reminder.lastTakenAt),
    takenHistory: (reminder.takenHistory ?? []).map((entry) => ({
      takenAt: toIso(entry.takenAt),
      note: entry.note || ''
    })),
    createdAt: toIso(reminder.createdAt),
    updatedAt: toIso(reminder.updatedAt)
  };
}

function readBoolean(body, key, fields) {
  if (body[key] === undefined) return true;
  if (typeof body[key] !== 'boolean') {
    fields[key] = 'Valeur vrai ou faux attendue.';
  }
  return body[key];
}

/** Minuit UTC du jour demandé, ou null si la date n'existe pas (ex. 2026-02-30). */
function parseDay(value) {
  if (typeof value !== 'string' || !DATE_RE.test(value)) return null;
  const day = new Date(`${value}T00:00:00.000Z`);
  return !Number.isNaN(day.getTime()) && day.toISOString().startsWith(value) ? day : null;
}

/** Durée du traitement : aucune date (continu) ou les deux, dernier jour inclus. */
function validateTreatment(body, frequency, daysOfWeek, fields) {
  const startDate = body.startDate ?? null;
  const endDate = body.endDate ?? null;
  if (startDate === null && endDate === null) return { startDate, endDate };

  const start = parseDay(startDate);
  const end = parseDay(endDate);
  if (!start) fields.startDate = 'La date de début est invalide.';
  if (!end) fields.endDate = 'La date de fin est invalide.';
  if (!start || !end) return { startDate: null, endDate: null };

  const days = Math.round((end - start) / DAY_MS) + 1;
  if (days < 1) {
    fields.endDate = 'La date de fin doit être après la date de début.';
  } else if (days > MAX_TREATMENT_DAYS) {
    fields.endDate = `Un traitement ne peut pas dépasser ${MAX_TREATMENT_DAYS} jours.`;
  } else if (frequency === 'WEEKLY' && days < 7 && daysOfWeek.length > 0) {
    const covered = Array.from({ length: days }, (_, i) => new Date(start.getTime() + i * DAY_MS).getUTCDay() || 7);
    if (!covered.some((day) => daysOfWeek.includes(day))) {
      fields.daysOfWeek = 'Aucun des jours choisis ne tombe pendant le traitement.';
    }
  }
  return { startDate, endDate };
}

function validateReminderBody(body) {
  const fields = {};

  const medicationName = cleanText(body.medicationName);
  if (medicationName.length < 2 || medicationName.length > 120) {
    fields.medicationName = 'Le nom du médicament doit contenir entre 2 et 120 caractères.';
  }

  const dosage = cleanText(body.dosage);
  if (dosage.length === 0 || dosage.length > 60) {
    fields.dosage = 'Le dosage est obligatoire (60 caractères max).';
  }

  const scheduleTime = cleanText(body.scheduleTime);
  if (!TIME_RE.test(scheduleTime)) {
    fields.scheduleTime = 'L\'heure de prise doit être au format HH:mm.';
  }

  const frequency = body.frequency === undefined ? 'DAILY' : body.frequency;
  let daysOfWeek = [];
  if (!FREQUENCIES.includes(frequency)) {
    fields.frequency = 'Fréquence invalide.';
  } else if (frequency === 'WEEKLY') {
    const days = Array.isArray(body.daysOfWeek) ? body.daysOfWeek : [];
    const allValid = days.every((day) => Number.isInteger(day) && day >= 1 && day <= 7);
    if (days.length === 0 || !allValid) {
      fields.daysOfWeek = 'Choisissez au moins un jour de la semaine.';
    } else {
      daysOfWeek = [...new Set(days)].sort((a, b) => a - b);
    }
  }

  const { startDate, endDate } = validateTreatment(body, frequency, daysOfWeek, fields);

  const instructions = cleanText(body.instructions);
  if (instructions.length > 300) {
    fields.instructions = 'Les consignes ne peuvent pas dépasser 300 caractères.';
  }

  const isActive = readBoolean(body, 'isActive', fields);
  const snoozeGestureEnabled = readBoolean(body, 'snoozeGestureEnabled', fields);

  if (Object.keys(fields).length > 0) {
    throw ApiError.validation(fields);
  }

  return {
    medicationName,
    dosage,
    scheduleTime,
    frequency,
    daysOfWeek,
    startDate,
    endDate,
    instructions: instructions || null,
    isActive,
    snoozeGestureEnabled
  };
}

async function findOwnedReminder(userId, reminderId) {
  const reminder = isRecordId(reminderId)
    ? await MedicationReminder.findByPk(reminderId, { ...WITH_HISTORY, order: [BY_INTAKE] })
    : null;
  if (!reminder) {
    throw ApiError.notFound('REMINDER_NOT_FOUND', 'Rappel introuvable.');
  }
  if (String(reminder.userId) !== String(userId)) {
    throw ApiError.forbidden('FORBIDDEN', 'Vous n\'avez pas accès à ce rappel.');
  }
  return reminder;
}

exports.listReminders = async (req, res, next) => {
  try {
    const items = await MedicationReminder.findAll({
      where: { userId: req.user.id },
      ...WITH_HISTORY,
      order: [['scheduleTime', 'ASC'], ['createdAt', 'ASC'], ['id', 'ASC'], BY_INTAKE]
    });
    return res.status(200).json(items.map(formatReminder));
  } catch (error) {
    return next(error);
  }
};

exports.createReminder = async (req, res, next) => {
  try {
    const data = validateReminderBody(req.body || {});
    // Un jour de marge : le serveur ne connaît pas le fuseau horaire du téléphone.
    if (data.endDate && parseDay(data.endDate).getTime() < Date.now() - 2 * DAY_MS) {
      throw ApiError.validation({ endDate: 'Ce traitement est déjà terminé.' });
    }
    const created = await MedicationReminder.create({ ...data, userId: req.user.id });
    return res.status(201).json(formatReminder(created));
  } catch (error) {
    return next(error);
  }
};

exports.updateReminder = async (req, res, next) => {
  try {
    const reminder = await findOwnedReminder(req.user.id, req.params.id);
    const data = validateReminderBody(req.body || {});

    // Un report en cours n'a plus de sens si l'horaire change ou si le rappel est mis en pause.
    const scheduleChanged =
      data.scheduleTime !== reminder.scheduleTime ||
      data.frequency !== reminder.frequency ||
      data.daysOfWeek.join() !== reminder.daysOfWeek.join() ||
      data.startDate !== (reminder.startDate ?? null) ||
      data.endDate !== (reminder.endDate ?? null);
    if (scheduleChanged || !data.isActive) {
      reminder.snoozedUntil = null;
    }

    reminder.set(data);
    await reminder.save();
    return res.status(200).json(formatReminder(reminder));
  } catch (error) {
    return next(error);
  }
};

exports.deleteReminder = async (req, res, next) => {
  try {
    const reminder = await findOwnedReminder(req.user.id, req.params.id);
    await reminder.destroy();
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
};

/** Seule route qui enregistre une prise : elle répond à une action manuelle du patient. */
exports.confirmIntake = async (req, res, next) => {
  try {
    const reminder = await findOwnedReminder(req.user.id, req.params.id);
    const note = cleanText(req.body?.note);
    if (note.length > 200) {
      throw ApiError.validation({ note: 'La note ne peut pas dépasser 200 caractères.' });
    }

    const takenAt = new Date();
    await sequelize.transaction(async (transaction) => {
      const intake = await MedicationIntake.create({ reminderId: reminder.id, takenAt, note }, { transaction });
      await reminder.update({ lastTakenAt: takenAt, snoozedUntil: null }, { transaction });
      reminder.takenHistory.push(intake);
    });
    return res.status(200).json(formatReminder(reminder));
  } catch (error) {
    return next(error);
  }
};

/** Report de 10 minutes : ne touche jamais à lastTakenAt ni à takenHistory. */
exports.snoozeReminder = async (req, res, next) => {
  try {
    const reminder = await findOwnedReminder(req.user.id, req.params.id);
    if (!reminder.isActive) {
      throw ApiError.conflict('REMINDER_PAUSED', 'Ce rappel est en pause.');
    }
    reminder.snoozedUntil = new Date(Date.now() + SNOOZE_MINUTES * 60 * 1000);
    await reminder.save();
    return res.status(200).json(formatReminder(reminder));
  } catch (error) {
    return next(error);
  }
};
