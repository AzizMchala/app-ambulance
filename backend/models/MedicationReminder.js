const mongoose = require('mongoose');

const FREQUENCIES = ['DAILY', 'WEEKLY'];
const TIME_RE = /^([01]\d|2[0-3]):[0-5]\d$/;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

const takenEntrySchema = new mongoose.Schema(
  {
    takenAt: { type: Date, required: true },
    note: { type: String, default: '', trim: true, maxlength: 200 }
  },
  { _id: false }
);

const medicationReminderSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true
    },
    medicationName: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 120
    },
    dosage: {
      type: String,
      required: true,
      trim: true,
      maxlength: 60
    },
    // Heure locale du téléphone, une seule heure par rappel.
    scheduleTime: {
      type: String,
      required: true,
      match: TIME_RE
    },
    // DAILY = tous les jours, WEEKLY = seulement les jours listés dans daysOfWeek.
    frequency: {
      type: String,
      enum: FREQUENCIES,
      default: 'DAILY',
      required: true
    },
    // 1 = lundi ... 7 = dimanche (vide pour DAILY).
    daysOfWeek: {
      type: [Number],
      default: []
    },
    // Jours locaux AAAA-MM-JJ, dernier jour inclus. Les deux à null = traitement continu.
    startDate: {
      type: String,
      default: null,
      match: DATE_RE
    },
    endDate: {
      type: String,
      default: null,
      match: DATE_RE
    },
    instructions: {
      type: String,
      default: null,
      trim: true,
      maxlength: 300
    },
    isActive: {
      type: Boolean,
      default: true,
      required: true
    },
    snoozeGestureEnabled: {
      type: Boolean,
      default: true,
      required: true
    },
    snoozedUntil: {
      type: Date,
      default: null
    },
    lastTakenAt: {
      type: Date,
      default: null
    },
    takenHistory: {
      type: [takenEntrySchema],
      default: []
    }
  },
  { timestamps: true }
);

module.exports = mongoose.model('MedicationReminder', medicationReminderSchema);
module.exports.FREQUENCIES = FREQUENCIES;
module.exports.TIME_RE = TIME_RE;
module.exports.DATE_RE = DATE_RE;
