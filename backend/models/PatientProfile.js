const mongoose = require('mongoose');

const GENDERS = ['FEMALE', 'MALE', 'OTHER'];
const BLOOD_TYPES = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

const patientProfileSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      unique: true
    },
    dateOfBirth: {
      type: Date,
      default: null
    },
    gender: {
      type: String,
      enum: [...GENDERS, null],
      default: null
    },
    address: {
      type: String,
      default: null,
      trim: true,
      maxlength: 255
    },
    city: {
      type: String,
      default: null,
      trim: true,
      maxlength: 80
    },
    bloodType: {
      type: String,
      enum: [...BLOOD_TYPES, null],
      default: null
    },
    allergies: {
      type: String,
      default: null,
      trim: true,
      maxlength: 500
    },
    medicalNotes: {
      type: String,
      default: null,
      trim: true,
      maxlength: 1000
    }
  },
  { timestamps: true }
);

module.exports = mongoose.model('PatientProfile', patientProfileSchema);
module.exports.GENDERS = GENDERS;
module.exports.BLOOD_TYPES = BLOOD_TYPES;
