const mongoose = require('mongoose');
const MedicationReminder = require('../models/MedicationReminder');
const { ApiError } = require('../middlewares/errorHandler');

const { FREQUENCIES, TIME_RE } = MedicationReminder;
const SNOOZE_MINUTES = 10;

function cleanText(value) {
  return typeof value === 'string' ? value.trim() : '';
}

function toIso(date) {
  return date ? date.toISOString() : null;
}

function formatReminder(reminder) {
  return {
    id: String(reminder._id),
    medicationName: reminder.medicationName,
    dosage: reminder.dosage,
    scheduleTime: reminder.scheduleTime,
    frequency: reminder.frequency,
    daysOfWeek: [...reminder.daysOfWeek],
    instructions: reminder.instructions ?? null,
    isActive: reminder.isActive,
    snoozeGestureEnabled: reminder.snoozeGestureEnabled,
    snoozedUntil: toIso(reminder.snoozedUntil),
    lastTakenAt: toIso(reminder.lastTakenAt),
    takenHistory: reminder.takenHistory.map((entry) => ({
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
    instructions: instructions || null,
    isActive,
    snoozeGestureEnabled
  };
}

async function findOwnedReminder(userId, reminderId) {
  const reminder = mongoose.Types.ObjectId.isValid(reminderId)
    ? await MedicationReminder.findById(reminderId)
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
    const items = await MedicationReminder.find({ userId: req.user._id })
      .sort({ scheduleTime: 1, createdAt: 1, _id: 1 });
    return res.status(200).json(items.map(formatReminder));
  } catch (error) {
    return next(error);
  }
};

exports.createReminder = async (req, res, next) => {
  try {
    const data = validateReminderBody(req.body || {});
    const created = await MedicationReminder.create({ ...data, userId: req.user._id });
    return res.status(201).json(formatReminder(created));
  } catch (error) {
    return next(error);
  }
};

exports.updateReminder = async (req, res, next) => {
  try {
    const reminder = await findOwnedReminder(req.user._id, req.params.id);
    const data = validateReminderBody(req.body || {});

    // Un report en cours n'a plus de sens si l'horaire change ou si le rappel est mis en pause.
    const scheduleChanged =
      data.scheduleTime !== reminder.scheduleTime ||
      data.frequency !== reminder.frequency ||
      data.daysOfWeek.join() !== reminder.daysOfWeek.join();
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
    const reminder = await findOwnedReminder(req.user._id, req.params.id);
    await reminder.deleteOne();
    return res.status(204).send();
  } catch (error) {
    return next(error);
  }
};

/** Seule route qui enregistre une prise : elle répond à une action manuelle du patient. */
exports.confirmIntake = async (req, res, next) => {
  try {
    const reminder = await findOwnedReminder(req.user._id, req.params.id);
    const note = cleanText(req.body?.note);
    if (note.length > 200) {
      throw ApiError.validation({ note: 'La note ne peut pas dépasser 200 caractères.' });
    }

    const takenAt = new Date();
    reminder.lastTakenAt = takenAt;
    reminder.takenHistory.push({ takenAt, note });
    reminder.snoozedUntil = null;
    await reminder.save();
    return res.status(200).json(formatReminder(reminder));
  } catch (error) {
    return next(error);
  }
};

/** Report de 10 minutes : ne touche jamais à lastTakenAt ni à takenHistory. */
exports.snoozeReminder = async (req, res, next) => {
  try {
    const reminder = await findOwnedReminder(req.user._id, req.params.id);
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
