const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');
const { text, id } = require('./fields');

const ROLES = ['PATIENT', 'RESPONDER', 'PARAMEDIC', 'ADMIN'];

const User = sequelize.define(
  'User',
  {
    id,
    fullName: text('fullName', 120, { allowNull: false, validate: { len: [2, 120] } }),
    email: {
      type: DataTypes.STRING(190),
      allowNull: false,
      set(value) {
        this.setDataValue('email', typeof value === 'string' ? value.trim().toLowerCase() : value);
      }
    },
    phone: text('phone', 30),
    passwordHash: DataTypes.STRING(100),
    authProvider: { type: DataTypes.STRING(10), allowNull: false, defaultValue: 'LOCAL', validate: { isIn: [['LOCAL', 'GOOGLE']] } },
    googleId: DataTypes.STRING(64),
    biometricTokenHash: DataTypes.STRING(64),
    resetCodeHash: DataTypes.STRING(64),
    resetCodeExpiresAt: DataTypes.DATE,
    resetCodeAttempts: { type: DataTypes.INTEGER, allowNull: false, defaultValue: 0 },
    role: { type: DataTypes.STRING(20), allowNull: false, defaultValue: 'PATIENT', validate: { isIn: [ROLES] } },
    isActive: { type: DataTypes.BOOLEAN, allowNull: false, defaultValue: true },
    avatarUrl: DataTypes.STRING(500)
  },
  { tableName: 'users' }
);

module.exports = User;
module.exports.ROLES = ROLES;
