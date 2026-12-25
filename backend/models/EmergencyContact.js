const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');
const { text, id } = require('./fields');

// L'unicité du contact principal est garantie par l'index uq_emergency_contacts_primary.
const EmergencyContact = sequelize.define(
  'EmergencyContact',
  {
    id,
    patientId: { type: DataTypes.BIGINT, allowNull: false },
    fullName: text('fullName', 120, { allowNull: false, validate: { len: [2, 120] } }),
    relationship: text('relationship', 40),
    phone: text('phone', 30, { allowNull: false }),
    isPrimary: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: false }
  },
  { tableName: 'emergency_contacts' }
);

module.exports = EmergencyContact;
