const mongoose = require('mongoose');

const ROLES = ['PATIENT', 'RESPONDER', 'PARAMEDIC', 'ADMIN'];

const userSchema = new mongoose.Schema(
  {
    fullName: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 120
    },
    email: {
      type: String,
      required: true,
      unique: true,
      lowercase: true,
      trim: true,
      maxlength: 190
    },
    phone: {
      type: String,
      default: null,
      trim: true,
      maxlength: 30
    },
    passwordHash: {
      type: String,
      default: null
    },
    authProvider: {
      type: String,
      enum: ['LOCAL', 'GOOGLE'],
      default: 'LOCAL',
      required: true
    },
    googleId: {
      type: String,
      default: null
    },
    biometricTokenHash: {
      type: String,
      default: null
    },
    resetCodeHash: {
      type: String,
      default: null
    },
    resetCodeExpiresAt: {
      type: Date,
      default: null
    },
    resetCodeAttempts: {
      type: Number,
      default: 0
    },
    role: {
      type: String,
      enum: ROLES,
      default: 'PATIENT',
      required: true
    },
    isActive: {
      type: Boolean,
      default: true,
      required: true
    },
    avatarUrl: {
      type: String,
      default: null
    }
  },
  { timestamps: true }
);

module.exports = mongoose.model('User', userSchema);
module.exports.ROLES = ROLES;
