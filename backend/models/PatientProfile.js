const { DataTypes } = require('sequelize');
const { sequelize } = require('../config/database');
const { text, id } = require('./fields');

const GENDERS = ['FEMALE', 'MALE', 'OTHER'];
const BLOOD_TYPES = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

const PatientProfile = sequelize.define(
  'PatientProfile',
  {
    id,
    userId: { type: DataTypes.BIGINT, allowNull: false, unique: true },
    dateOfBirth: DataTypes.DATEONLY,
    gender: { type: DataTypes.STRING(10), validate: { isIn: [GENDERS] } },
    address: text('address', 255),
    city: text('city', 80),
    bloodType: { type: DataTypes.STRING(3), validate: { isIn: [BLOOD_TYPES] } },
    allergies: text('allergies', 500),
    medicalNotes: text('medicalNotes', 1000)
  },
  { tableName: 'patient_profiles' }
);

module.exports = PatientProfile;
module.exports.GENDERS = GENDERS;
module.exports.BLOOD_TYPES = BLOOD_TYPES;
