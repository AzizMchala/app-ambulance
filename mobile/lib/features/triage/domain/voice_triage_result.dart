import 'package:flutter/foundation.dart';

/// Niveau de gravité clinique issu du triage IA.
enum TriageSeverity {
  p0Vital('P0', 'P0 Vital'),
  p1Urgent('P1', 'P1 Urgent'),
  p2Moderate('P2', 'P2 Modéré');

  const TriageSeverity(this.code, this.label);

  final String code;
  final String label;

  static TriageSeverity fromCode(String? code) {
    return switch (code?.toUpperCase()) {
      'P0' => TriageSeverity.p0Vital,
      'P1' => TriageSeverity.p1Urgent,
      _ => TriageSeverity.p2Moderate,
    };
  }
}

/// Fiche structurée de triage vocal IA transmise au médecin régulateur du SAMU.
@immutable
class VoiceTriageResult {
  const VoiceTriageResult({
    required this.id,
    required this.transcript,
    required this.severity,
    required this.severityLabel,
    required this.symptoms,
    required this.estimatedAge,
    required this.location,
    required this.dispatchUnit,
    required this.suspectedCondition,
    required this.immediateInstructions,
    required this.regulatorBrief,
    required this.aiEngine,
    required this.etaMinutes,
    required this.dispatchedAt,
    this.patientHint,
    this.isOfflineFallback = false,
  });

  final String id;
  final String transcript;
  final TriageSeverity severity;
  final String severityLabel;
  final List<String> symptoms;
  final String estimatedAge;
  final String? patientHint;
  final String location;
  final String dispatchUnit;
  final String suspectedCondition;
  final List<String> immediateInstructions;
  final String regulatorBrief;
  final String aiEngine;
  final int etaMinutes;
  final DateTime dispatchedAt;
  final bool isOfflineFallback;

  factory VoiceTriageResult.fromJson(Map<String, Object?> json) {
    final severity = TriageSeverity.fromCode(json['severity'] as String?);
    final rawSymptoms = (json['symptoms'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];
    final rawInstructions =
        (json['immediateInstructions'] as List?)?.map((e) => e.toString()).toList() ?? const <String>[];

    return VoiceTriageResult(
      id: (json['id'] as String?) ?? 'local-${DateTime.now().millisecondsSinceEpoch}',
      transcript: (json['transcript'] as String?) ?? '',
      severity: severity,
      severityLabel: (json['severityLabel'] as String?) ?? severity.label,
      symptoms: rawSymptoms,
      estimatedAge: (json['estimatedAge'] as String?) ?? 'Non précisé',
      patientHint: json['patientHint'] as String?,
      location: (json['location'] as String?) ?? 'Position GPS à confirmer',
      dispatchUnit: (json['dispatchUnit'] as String?) ?? 'Ambulance médicalisée',
      suspectedCondition: (json['suspectedCondition'] as String?) ?? 'Urgence à évaluer',
      immediateInstructions: rawInstructions,
      regulatorBrief: (json['regulatorBrief'] as String?) ?? '',
      aiEngine: (json['aiEngine'] as String?) ?? 'clinical-nlp',
      etaMinutes: (json['etaMinutes'] as num?)?.toInt() ?? 7,
      dispatchedAt: DateTime.tryParse((json['dispatchedAt'] as String?) ?? '') ?? DateTime.now(),
    );
  }
}

/// Moteur de repli local hors-ligne pour garantir un triage même sans connexion réseau.
abstract final class VoiceTriageLocalFallback {
  static VoiceTriageResult analyze(String transcript) {
    final raw = transcript.trim();
    final norm = _normalize(raw);

    final symptoms = <String>[];
    var p0Score = 0;
    var p1Score = 0;
    var suspectedCondition = 'Malaise ou urgence médicale à évaluer';
    var instructions = <String>[
      'Ambulance demandée',
      'Restez avec la victime',
      'Ne lui donnez rien à boire',
    ];

    final hasChestPain = RegExp(r'(douleur.*poitrine|mal.*poitrine|thoracique|oppression|coeur|cardiaque)').hasMatch(norm);
    final hasBreathingIssue =
        RegExp(r"(respire mal|du mal a respirer|essouffl|etouff|asphyx|dyspnee|manque d'air|ne respire)")
            .hasMatch(norm);
    final hasUnconscious =
        RegExp(r'(inconscient|repond plus|repond pas|evanoui|perdu connaissance|coma)').hasMatch(norm);
    final hasCardiacArrest = RegExp(r'(arret cardiaque|ne respire plus|plus de pouls|bouge plus)').hasMatch(norm);
    final hasSevereBleeding =
        RegExp(r'(saigne beaucoup|hemorragie|perd beaucoup de sang|plaie profonde)').hasMatch(norm);
    final hasTrauma = RegExp(r'(accident|voiture|moto|renverse|chute|tombe|fracture|casse|choc|tete)').hasMatch(norm);

    if (hasChestPain) {
      symptoms.add('Douleur thoracique');
      p0Score += 3;
    }
    if (hasBreathingIssue) {
      symptoms.add('Détresse respiratoire');
      p0Score += 3;
    }
    if (hasCardiacArrest) {
      symptoms.add('Suspicion arrêt cardio-respiratoire');
      p0Score += 5;
    }
    if (hasUnconscious) {
      symptoms.add('Perte de connaissance');
      p0Score += 4;
    }
    if (hasSevereBleeding) {
      symptoms.add('Hémorragie importante');
      p0Score += 4;
    }
    if (hasTrauma) {
      symptoms.add('Traumatisme / accident');
      p1Score += 3;
    }
    if (symptoms.isEmpty) {
      symptoms.add('Symptôme aigu signalé à la voix');
      p1Score += 1;
    }

    var severity = TriageSeverity.p2Moderate;
    var dispatchUnit = 'Véhicule léger médicalisé';
    var etaMinutes = 11;

    if (p0Score >= 3) {
      severity = TriageSeverity.p0Vital;
      dispatchUnit = 'Ambulance réanimatrice (SMUR)';
      etaMinutes = 6;
    } else if (p1Score >= 2 || p0Score >= 1) {
      severity = TriageSeverity.p1Urgent;
      dispatchUnit = 'Ambulance médicalisée';
      etaMinutes = 8;
    }

    if (hasChestPain && hasBreathingIssue) {
      suspectedCondition = 'Suspicion syndrome coronarien aigu / détresse respiratoire';
      instructions = const [
        'Ambulance demandée',
        'Restez avec lui',
        'Ne lui donnez rien à boire',
      ];
    } else if (hasUnconscious) {
      suspectedCondition = 'Altération sévère de la conscience';
      instructions = const [
        'Ambulance SMUR demandée',
        'Placez en position latérale (PLS)',
        'Ne lui donnez rien à boire',
      ];
    } else if (hasSevereBleeding) {
      suspectedCondition = 'Hémorragie active nécessitant contrôle immédiat';
      instructions = const [
        'Ambulance demandée',
        'Comprimez fort avec un linge propre',
        'Allongez la victime et couvrez-la',
      ];
    } else if (hasTrauma) {
      suspectedCondition = 'Traumatisme aigu — Risque rachis / fracture';
      instructions = const [
        'Ambulance demandée',
        'Ne déplacez pas le blessé',
        'Ne lui donnez rien à boire',
      ];
    }

    final (estimatedAge, patientHint) = _extractAgeAndPatient(norm, raw);
    final location = _extractLocation(raw);
    final subject = patientHint != null ? '$patientHint ($estimatedAge)' : estimatedAge;
    final brief =
        '[${severity.label.toUpperCase()}] $subject — Motif: ${symptoms.join(', ')} — Suspicion: $suspectedCondition — Loc: $location — Moyen: $dispatchUnit';

    return VoiceTriageResult(
      id: 'offline-${DateTime.now().millisecondsSinceEpoch}',
      transcript: raw,
      severity: severity,
      severityLabel: severity.label,
      symptoms: symptoms,
      estimatedAge: estimatedAge,
      patientHint: patientHint,
      location: location,
      dispatchUnit: dispatchUnit,
      suspectedCondition: suspectedCondition,
      immediateInstructions: instructions,
      regulatorBrief: brief,
      aiEngine: 'offline-clinical-nlp',
      etaMinutes: etaMinutes,
      dispatchedAt: DateTime.now(),
      isOfflineFallback: true,
    );
  }

  static String _normalize(String s) {
    const src = 'àâäáãåçèéêëìíîïñòóôöõøùúûüýÿ';
    const dst = 'aaaaaaceeeeiiiinoooooouuuuyy';
    final lower = s.toLowerCase();
    final buf = StringBuffer();
    for (final code in lower.runes) {
      final ch = String.fromCharCode(code);
      final idx = src.indexOf(ch);
      buf.write(idx >= 0 ? dst[idx] : ch);
    }
    return buf.toString();
  }

  static (String, String?) _extractAgeAndPatient(String norm, String raw) {
    final ageMatch = RegExp(r'(\d{1,3})\s*ans?\b', caseSensitive: false).firstMatch(raw);
    final explicit = ageMatch != null ? '${ageMatch.group(1)} ans' : null;
    if (RegExp(r'\b(mon pere|papa|grand-pere)\b').hasMatch(norm)) {
      return (explicit ?? 'Senior (~60-75 ans)', 'Père / Senior');
    }
    if (RegExp(r'\b(ma mere|maman|grand-mere)\b').hasMatch(norm)) {
      return (explicit ?? 'Senior (~60-75 ans)', 'Mère / Senior');
    }
    if (RegExp(r'\b(bebe|nourrisson)\b').hasMatch(norm)) {
      return (explicit ?? 'Nourrisson (< 2 ans)', 'Nourrisson');
    }
    if (RegExp(r'\b(fils|fille|enfant)\b').hasMatch(norm)) {
      return (explicit ?? 'Enfant (~4-12 ans)', 'Enfant');
    }
    return (explicit ?? 'Adulte (âge estimé non précisé)', null);
  }

  static String _extractLocation(String raw) {
    final re = RegExp(
      r'((?:avenue|av\.?|rue|boulevard|bd\.?|route|place|clinique|hopital)\s+[A-Za-zÀ-ÿ0-9\x27 -]{3,55})',
      caseSensitive: false,
    );
    final match = re.firstMatch(raw);
    if (match != null && match.group(1) != null) {
      final text = match.group(1)!.trim().replaceAll(RegExp(r'[.,;!?]+$'), '');
      if (text.length >= 4) {
        return '${text[0].toUpperCase()}${text.substring(1)}';
      }
    }
    return 'Localisation vocale non précisée (GPS requis)';
  }
}
