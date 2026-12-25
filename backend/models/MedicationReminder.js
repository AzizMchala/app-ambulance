const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');
const { text, id } = require('./fields');

const FREQUENCIES = ['DAILY', 'WEEKLY'];
const TIME_RE = /^([01]\d|2[0-3]):[0-5]\d$/;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

const MedicationReminder = sequelize.define(
  'MedicationReminder',
  {
    id,
    userId: { type: DataTypes.BIGINT, allowNull: false },
    medicationName: text('medicationName', 120, { allowNull: false, validate: { len: [2, 120] } }),
    dosage: text('dosage', 60, { allowNull: false }),
    // Heure locale du téléphone, une seule heure par rappel.
    scheduleTime: { type: DataTypes.CHAR(5), allowNull: false, validate: { is: TIME_RE } },
    // DAILY = tous les jours, WEEKLY = seulement les jours listés dans daysOfWeek.
    frequency: { type: DataTypes.STRING(10), allowNull: false, defaultValue: 'DAILY', validate: { isIn: [FREQUENCIES] } },
    // 1 = lundi ... 7 = dimanche (vide pour DAILY).
    daysOfWeek: { type: DataTypes.ARRAY(DataTypes.INTEGER), allowNull: false, defaultValue: [] },
    // Jours locaux AAAA-MM-JJ, dernier jour inclus. Les deux à null = traitement continu.
    startDate: DataTypes.DATEONLY,
    endDate: DataTypes.DATEONLY,
    instructions: text('instructions', 300),
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
    snoozeGestureEnabled: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
    snoozedUntil: DataTypes.DATE,
    lastTakenAt: DataTypes.DATE
  },
  { tableName: 'medication_reminders' }
);

const MedicationIntake = sequelize.define(
  'MedicationIntake',
  {
    id,
    reminderId: { type: DataTypes.BIGINT, allowNull: false },
    takenAt: { type: DataTypes.DATE, allowNull: false },
    note: text('note', 200, { allowNull: false, defaultValue: '' })
  },
  { tableName: 'medication_intakes', timestamps: false }
);

MedicationReminder.hasMany(MedicationIntake, { as: 'takenHistory', foreignKey: 'reminderId' });

module.exports = MedicationReminder;
module.exports.MedicationIntake = MedicationIntake;
module.exports.FREQUENCIES = FREQUENCIES;
module.exports.TIME_RE = TIME_RE;
module.exports.DATE_RE = DATE_RE;
