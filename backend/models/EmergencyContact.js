const mongoose = require('mongoose');

const emergencyContactSchema = new mongoose.Schema(
  {
    patientId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true
    },
    fullName: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 120
    },
    relationship: {
      type: String,
      default: null,
      trim: true,
      maxlength: 40
    },
    phone: {
      type: String,
      required: true,
      trim: true,
      maxlength: 30
    },
    isPrimary: {
      type: Boolean,
      default: false,
      required: true
    }
  },
  { timestamps: true }
);

// Index de tri par patient + unicité d'un seul contact principal par patient côté MongoDB
emergencyContactSchema.index(
  { patientId: 1, isPrimary: -1, createdAt: 1 },
  { name: 'ix_emergency_contacts_patient' }
);

emergencyContactSchema.index(
  { patientId: 1 },
  {
    name: 'uq_emergency_contacts_primary',
    unique: true,
    partialFilterExpression: { isPrimary: true }
  }
);

module.exports = mongoose.model('EmergencyContact', emergencyContactSchema);
