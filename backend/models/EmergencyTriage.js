const mongoose = require('mongoose');

const emergencyTriageSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
      index: true
    },
    transcript: {
      type: String,
      required: true,
      trim: true,
      maxlength: 2000
    },
    severity: {
      type: String,
      enum: ['P0', 'P1', 'P2'],
      required: true
    },
    severityLabel: {
      type: String,
      required: true
    },
    symptoms: {
      type: [String],
      default: []
    },
    estimatedAge: {
      type: String,
      default: 'Non précisé'
    },
    patientHint: {
      type: String,
      default: null
    },
    location: {
      type: String,
      default: 'Position GPS à confirmer'
    },
    dispatchUnit: {
      type: String,
      required: true
    },
    suspectedCondition: {
      type: String,
      required: true
    },
    immediateInstructions: {
      type: [String],
      default: []
    },
    regulatorBrief: {
      type: String,
      required: true
    },
    aiEngine: {
      type: String,
      default: 'clinical-nlp'
    },
    etaMinutes: {
      type: Number,
      default: 7
    },
    status: {
      type: String,
      enum: ['DISPATCHED', 'COMPLETED'],
      default: 'DISPATCHED'
    }
  },
  { timestamps: true }
);

module.exports = mongoose.model('EmergencyTriage', emergencyTriageSchema);
