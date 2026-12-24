function normalize(text) {
  return String(text || '')
    .toLowerCase()
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '');
}

function extractLocation(rawText) {
  const patterns = [
    /(?:on est|nous sommes|je suis|situ[eé]s?|au niveau d[eu']|devant|pr[eè]s d[eu']|[àa])\s+((?:avenue|av\.?|rue|boulevard|bd\.?|route|impasse|cit[eé]|quartier|place|rond[- ]point|h[oô]pital|clinique|lyc[eé]e|facult[eé]|mosqu[eé]e)[^,.;!\n]{2,60})/i,
    /((?:avenue|av\.?|rue|boulevard|bd\.?|route|place)\s+[A-Za-zÀ-ÿ0-9' -]{3,55})/i
  ];
  for (const re of patterns) {
    const match = rawText.match(re);
    if (match && match[1]) {
      const cleaned = match[1].trim().replace(/[.,;!?]+$/, '');
      if (cleaned.length >= 4) {
        return cleaned.charAt(0).toUpperCase() + cleaned.slice(1);
      }
    }
  }
  return 'Localisation vocale non précisée (GPS requis)';
}

function extractAgeAndPatient(norm, rawText) {
  const ageMatch = rawText.match(/(\d{1,3})\s*ans?\b/i);
  const explicitAge = ageMatch ? `${ageMatch[1]} ans` : null;

  if (/\b(bebe|nourrisson|nouveau[- ]ne)\b/.test(norm)) {
    return {
      estimatedAge: explicitAge || 'Nourrisson (< 2 ans)',
      patientHint: 'Nourrisson'
    };
  }
  if (/\b(mon fils|ma fille|enfant|gamin|petit)\b/.test(norm)) {
    return {
      estimatedAge: explicitAge || 'Enfant (~4-12 ans)',
      patientHint: 'Enfant'
    };
  }
  if (/\b(mon pere|papa|mon grand-pere|papy)\b/.test(norm)) {
    return {
      estimatedAge: explicitAge || 'Senior (~60-75 ans)',
      patientHint: 'Père / Senior'
    };
  }
  if (/\b(ma mere|maman|ma grand-mere|mamy)\b/.test(norm)) {
    return {
      estimatedAge: explicitAge || 'Senior (~60-75 ans)',
      patientHint: 'Mère / Senior'
    };
  }
  if (/\b(personne agee|vieux|vieille|senior|agee?)\b/.test(norm)) {
    return {
      estimatedAge: explicitAge || 'Senior (> 65 ans)',
      patientHint: 'Personne âgée'
    };
  }
  return {
    estimatedAge: explicitAge || 'Adulte (âge estimé non précisé)',
    patientHint: null
  };
}

/**
 * Moteur d'analyse clinique NLP français déterministe (toujours disponible, latence < 5ms).
 */
function analyzeTranscriptClinically(transcript, patientProfile = null) {
  const raw = String(transcript || '').trim();
  const norm = normalize(raw);

  const symptoms = [];
  let p0Score = 0;
  let p1Score = 0;
  let suspectedCondition = 'Malaise ou urgence médicale à évaluer';
  let instructions = [
    'Ambulance demandée',
    'Restez avec la victime',
    'Ne lui donnez rien à boire'
  ];

  const hasChestPain = /(douleur.*poitrine|mal.*poitrine|thoracique|oppression|coeur|cardiaque)/.test(norm);
  const hasBreathingIssue = /(respire mal|du mal a respirer|essouffl|etouff|asphyx|dyspnee|manque d'air|ne respire)/.test(norm);
  const hasUnconscious = /(inconscient|repond plus|repond pas|evanoui|perdu connaissance|coma)/.test(norm);
  const hasCardiacArrest = /(arret cardiaque|ne respire plus|plus de pouls|bouge plus)/.test(norm);
  const hasSevereBleeding = /(saigne beaucoup|hemorragie|perd beaucoup de sang|plaie profonde)/.test(norm);
  const hasStroke = /(parle plus|bouche deviee|paraly|bras engourdi|avc|faiblesse d'un cote)/.test(norm);
  const hasTrauma = /(accident|voiture|moto|renverse|chute|tombe|fracture|casse|choc|tete)/.test(norm);
  const hasAllergy = /(allergie|gonfle|oedeme|piqure|anaphylax)/.test(norm);
  const hasBurn = /(brule|brulure|incendie|eau bouillante)/.test(norm);
  const hasSeizure = /(convuls|epileps|tremble fort)/.test(norm);

  if (hasChestPain) {
    symptoms.push('Douleur thoracique');
    p0Score += 3;
  }
  if (hasBreathingIssue) {
    symptoms.push('Détresse respiratoire');
    p0Score += 3;
  }
  if (hasCardiacArrest) {
    symptoms.push('Suspicion arrêt cardio-respiratoire');
    p0Score += 5;
  }
  if (hasUnconscious) {
    symptoms.push('Perte de connaissance');
    p0Score += 4;
  }
  if (hasSevereBleeding) {
    symptoms.push('Hémorragie importante');
    p0Score += 4;
  }
  if (hasStroke) {
    symptoms.push('Déficit neurologique aigu (suspicion AVC)');
    p0Score += 4;
  }
  if (hasAllergy) {
    symptoms.push('Réaction allergique aiguë');
    p0Score += 3;
  }
  if (hasSeizure) {
    symptoms.push('Crise convulsive');
    p1Score += 3;
  }
  if (hasTrauma) {
    symptoms.push('Traumatisme / accident');
    p1Score += 3;
  }
  if (hasBurn) {
    symptoms.push('Brûlure thermique');
    p1Score += 2;
  }

  if (symptoms.length === 0) {
    symptoms.push('Symptôme aigu signalé à la voix');
    p1Score += 1;
  }

  let severity = 'P2';
  let severityLabel = 'P2 Modéré';
  let dispatchUnit = 'Véhicule léger médicalisé';
  let etaMinutes = 11;

  if (p0Score >= 3) {
    severity = 'P0';
    severityLabel = 'P0 Vital';
    dispatchUnit = 'Ambulance réanimatrice (SMUR)';
    etaMinutes = 6;
  } else if (p1Score >= 2 || p0Score >= 1) {
    severity = 'P1';
    severityLabel = 'P1 Urgent';
    dispatchUnit = 'Ambulance médicalisée';
    etaMinutes = 8;
  }

  if (hasCardiacArrest) {
    suspectedCondition = 'Arrêt cardio-respiratoire suspecté — Réanimation immédiate';
    instructions = [
      'Ambulance SMUR demandée',
      'Débutez le massage cardiaque',
      'Mettez le téléphone en haut-parleur'
    ];
  } else if (hasChestPain && hasBreathingIssue) {
    suspectedCondition = 'Suspicion syndrome coronarien aigu / détresse respiratoire';
    instructions = [
      'Ambulance demandée',
      'Restez avec lui',
      'Ne lui donnez rien à boire'
    ];
  } else if (hasChestPain) {
    suspectedCondition = 'Douleur thoracique aiguë — Risque coronarien';
    instructions = [
      'Ambulance demandée',
      'Mettez-le au repos assis',
      'Ne lui donnez rien à boire'
    ];
  } else if (hasUnconscious) {
    suspectedCondition = 'Altération sévère de la conscience';
    instructions = [
      'Ambulance SMUR demandée',
      'Placez en position latérale (PLS)',
      'Ne lui donnez rien à boire'
    ];
  } else if (hasSevereBleeding) {
    suspectedCondition = 'Hémorragie active nécessitant contrôle immédiat';
    instructions = [
      'Ambulance demandée',
      'Comprimez fort avec un linge propre',
      'Allongez la victime et couvrez-la'
    ];
  } else if (hasTrauma) {
    suspectedCondition = 'Traumatisme aigu — Risque rachis / fracture';
    instructions = [
      'Ambulance demandée',
      'Ne déplacez pas le blessé',
      'Ne lui donnez rien à boire'
    ];
  }

  const { estimatedAge, patientHint } = extractAgeAndPatient(norm, raw);
  const location = extractLocation(raw);

  const medicalAlerts = [];
  if (patientProfile) {
    if (patientProfile.bloodType) medicalAlerts.push(`Groupe ${patientProfile.bloodType}`);
    if (patientProfile.allergies) medicalAlerts.push(`Allergies: ${patientProfile.allergies}`);
    if (patientProfile.medicalNotes) medicalAlerts.push(`ATCD: ${patientProfile.medicalNotes}`);
  }

  const subjectLabel = patientHint ? `${patientHint} (${estimatedAge})` : estimatedAge;
  const briefParts = [
    `[${severityLabel.toUpperCase()}] ${subjectLabel}`,
    `Motif: ${symptoms.join(', ')}`,
    `Suspicion: ${suspectedCondition}`,
    `Loc: ${location}`,
    `Moyen: ${dispatchUnit}`
  ];
  if (medicalAlerts.length > 0) {
    briefParts.push(`Dossier patient: ${medicalAlerts.join(' | ')}`);
  }

  return {
    severity,
    severityLabel,
    symptoms,
    estimatedAge,
    patientHint,
    location,
    dispatchUnit,
    suspectedCondition,
    immediateInstructions: instructions,
    regulatorBrief: briefParts.join(' — '),
    etaMinutes,
    aiEngine: 'clinical-nlp'
  };
}

/**
 * Enrichit l'analyse via Gemini si GEMINI_API_KEY est configurée, avec repli automatique
 * vers le moteur clinique local en cas d'absence de clé ou d'erreur réseau.
 */
async function analyzeWithGeminiOrFallback(transcript, patientProfile = null) {
  const fallback = analyzeTranscriptClinically(transcript, patientProfile);
  const apiKey = (process.env.GEMINI_API_KEY || '').trim();
  if (!apiKey) {
    return fallback;
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 3500);
  try {
    const profileSummary = patientProfile
      ? `Dossier patient connu: nom=${patientProfile.fullName || ''}, groupe=${patientProfile.bloodType || 'inconnu'}, allergies=${patientProfile.allergies || 'aucune'}, notes=${patientProfile.medicalNotes || 'aucune'}.`
      : 'Patient ou témoin en mode invité.';

    const prompt = [
      'Tu es un médecin régulateur IA du SAMU (NAJD\'ALERTE).',
      'Analyse cette description vocale d\'urgence et réponds UNIQUEMENT en JSON valide.',
      profileSummary,
      `Transcription: "${transcript}"`,
      'Format JSON attendu:',
      '{',
      '  "severity": "P0" | "P1" | "P2",',
      '  "severityLabel": "P0 Vital" | "P1 Urgent" | "P2 Modéré",',
      '  "symptoms": ["..."],',
      '  "estimatedAge": "...",',
      '  "patientHint": "..." | null,',
      '  "location": "...",',
      '  "dispatchUnit": "Ambulance réanimatrice (SMUR)" | "Ambulance médicalisée" | "Véhicule léger médicalisé",',
      '  "suspectedCondition": "...",',
      '  "immediateInstructions": ["3 consignes très courtes et claires pour le témoin"],',
      '  "regulatorBrief": "Résumé médecin régulateur concis en une phrase",',
      '  "etaMinutes": 6',
      '}'
    ].join('\n');

    const url = `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=${encodeURIComponent(apiKey)}`;
    const response = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      signal: controller.signal,
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: {
          temperature: 0.1,
          responseMimeType: 'application/json'
        }
      })
    });

    if (!response.ok) return fallback;
    const payload = await response.json();
    const text = payload?.candidates?.[0]?.content?.parts?.[0]?.text;
    if (!text) return fallback;

    const parsed = JSON.parse(text);
    const validSeverity = ['P0', 'P1', 'P2'].includes(parsed.severity) ? parsed.severity : fallback.severity;
    const instructions = Array.isArray(parsed.immediateInstructions) && parsed.immediateInstructions.length >= 3
      ? parsed.immediateInstructions.slice(0, 3).map(String)
      : fallback.immediateInstructions;

    return {
      severity: validSeverity,
      severityLabel: parsed.severityLabel || fallback.severityLabel,
      symptoms: Array.isArray(parsed.symptoms) && parsed.symptoms.length > 0
        ? parsed.symptoms.map(String)
        : fallback.symptoms,
      estimatedAge: String(parsed.estimatedAge || fallback.estimatedAge),
      patientHint: parsed.patientHint ? String(parsed.patientHint) : fallback.patientHint,
      location: String(parsed.location || fallback.location),
      dispatchUnit: String(parsed.dispatchUnit || fallback.dispatchUnit),
      suspectedCondition: String(parsed.suspectedCondition || fallback.suspectedCondition),
      immediateInstructions: instructions,
      regulatorBrief: String(parsed.regulatorBrief || fallback.regulatorBrief),
      etaMinutes: Number.isFinite(Number(parsed.etaMinutes)) ? Number(parsed.etaMinutes) : fallback.etaMinutes,
      aiEngine: 'gemini'
    };
  } catch (_) {
    return fallback;
  } finally {
    clearTimeout(timer);
  }
}

module.exports = {
  analyzeTranscriptClinically,
  analyzeWithGeminiOrFallback
};
