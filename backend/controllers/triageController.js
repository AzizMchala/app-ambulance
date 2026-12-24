const EmergencyTriage = require('../models/EmergencyTriage');
const PatientProfile = require('../models/PatientProfile');
const { ApiError } = require('../middlewares/errorHandler');
const { analyzeWithGeminiOrFallback } = require('../services/voiceTriageService');

function formatTriage(doc) {
  return {
    id: doc._id.toString(),
    transcript: doc.transcript,
    severity: doc.severity,
    severityLabel: doc.severityLabel,
    symptoms: doc.symptoms,
    estimatedAge: doc.estimatedAge,
    patientHint: doc.patientHint,
    location: doc.location,
    dispatchUnit: doc.dispatchUnit,
    suspectedCondition: doc.suspectedCondition,
    immediateInstructions: doc.immediateInstructions,
    regulatorBrief: doc.regulatorBrief,
    aiEngine: doc.aiEngine,
    etaMinutes: doc.etaMinutes,
    status: doc.status,
    dispatchedAt: doc.createdAt
  };
}

exports.analyzeVoiceEmergency = async (req, res, next) => {
  try {
    const transcript = typeof req.body?.transcript === 'string' ? req.body.transcript.trim() : '';
    if (transcript.length < 5) {
      throw ApiError.validation(
        { transcript: 'Décrivez brièvement l\'urgence (5 caractères minimum).' },
        'Description vocale insuffisante pour lancer le triage.'
      );
    }

    let profile = null;
    if (req.user) {
      profile = await PatientProfile.findOne({ userId: req.user._id }).lean();
      if (profile) {
        profile = { ...profile, fullName: req.user.fullName };
      }
    }

    const analysis = await analyzeWithGeminiOrFallback(transcript, profile);
    const created = await EmergencyTriage.create({
      userId: req.user ? req.user._id : null,
      transcript,
      ...analysis
    });

    res.status(201).json(formatTriage(created));
  } catch (err) {
    next(err);
  }
};

exports.listTriages = async (req, res, next) => {
  try {
    const query = req.user ? { $or: [{ userId: req.user._id }, { userId: null }] } : { userId: null };
    const items = await EmergencyTriage.find(query).sort({ createdAt: -1 }).limit(25);
    res.status(200).json(items.map(formatTriage));
  } catch (err) {
    next(err);
  }
};

exports.getTriageById = async (req, res, next) => {
  try {
    const triage = await EmergencyTriage.findById(req.params.id);
    if (!triage) {
      throw ApiError.notFound('TRIAGE_NOT_FOUND', 'Fiche de triage introuvable.');
    }
    res.status(200).json(formatTriage(triage));
  } catch (err) {
    next(err);
  }
};
