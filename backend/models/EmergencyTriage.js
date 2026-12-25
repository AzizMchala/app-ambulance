const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');
const { text, id } = require('./fields');

const EmergencyTriage = sequelize.define(
  'EmergencyTriage',
  {
    id,
    // Identifiant exposé par l'API : il ne se devine pas.
    publicId: { type: DataTypes.UUID, allowNull: false, defaultValue: DataTypes.UUIDV4 },
    userId: DataTypes.BIGINT,
    transcript: text('transcript', 2000, { allowNull: false }),
    severity: { type: DataTypes.STRING(2), allowNull: false, validate: { isIn: [['P0', 'P1', 'P2']] } },
    severityLabel: { type: DataTypes.STRING(60), allowNull: false },
    symptoms: { type: DataTypes.ARRAY(DataTypes.TEXT), allowNull: false, defaultValue: [] },
    estimatedAge: { type: DataTypes.STRING(120), allowNull: false, defaultValue: 'Non précisé' },
    patientHint: DataTypes.STRING(255),
    location: { type: DataTypes.STRING(500), allowNull: false, defaultValue: 'Position GPS à confirmer' },
    dispatchUnit: { type: DataTypes.STRING(120), allowNull: false },
    suspectedCondition: { type: DataTypes.STRING(255), allowNull: false },
    immediateInstructions: { type: DataTypes.ARRAY(DataTypes.TEXT), allowNull: false, defaultValue: [] },
    regulatorBrief: { type: DataTypes.TEXT, allowNull: false },
    aiEngine: { type: DataTypes.STRING(40), allowNull: false, defaultValue: 'clinical-nlp' },
    etaMinutes: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 7 },
    status: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'DISPATCHED' }
  },
  { tableName: 'emergency_triages' }
);

module.exports = EmergencyTriage;
