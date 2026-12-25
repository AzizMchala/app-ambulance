const EmergencyTriage = require('../models/EmergencyTriage');
const PatientProfile = require('../models/PatientProfile');
const { ApiError } = require('../middlewares/errorHandler');
const { isUuid } = require('../utils/ids');
const { analyzeWithGeminiOrFallback } = require('../services/voiceTriageService');

function formatTriage(doc) {
  return {
    id: doc.publicId,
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
      profile = await PatientProfile.findOne({ where: { userId: req.user.id }, raw: true });
      if (profile) {
        profile = { ...profile, fullName: req.user.fullName };
      }
    }

    const analysis = await analyzeWithGeminiOrFallback(transcript, profile);
    const created = await EmergencyTriage.create({
      userId: req.user ? req.user.id : null,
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
    // Les fiches des invités restent sur leur téléphone : elles décrivent l'urgence et l'adresse d'inconnus.
    if (!req.user) return res.status(200).json([]);
    const items = await EmergencyTriage.findAll({
      where: { userId: req.user.id },
      order: [['createdAt', 'DESC'], ['id', 'DESC']],
      limit: 25
    });
    res.status(200).json(items.map(formatTriage));
  } catch (err) {
    next(err);
  }
};

exports.getTriageById = async (req, res, next) => {
  try {
    const triage = isUuid(req.params.id)
      ? await EmergencyTriage.findOne({ where: { publicId: req.params.id } })
      : null;
    // La fiche d'un compte n'est visible que par ce compte ; celle d'un invité, par qui possède son identifiant.
    if (!triage || (triage.userId !== null && triage.userId !== req.user?.id)) {
      throw ApiError.notFound('TRIAGE_NOT_FOUND', 'Fiche de triage introuvable.');
    }
    res.status(200).json(formatTriage(triage));
  } catch (err) {
    next(err);
  }
};
