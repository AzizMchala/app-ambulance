import 'package:flutter/foundation.dart';

enum VictimStatus {
  alive('ALIVE', 'Vivante'),
  deceasedOnArrival('DECEASED_ARRIVAL', 'Décédée à l’arrivée'),
  deceasedDuringTransport('DECEASED_TRANSPORT', 'Décédée pendant le transport');

  const VictimStatus(this.code, this.label);

  final String code;
  final String label;
}

/// Mission réelle sans rapport, avec ce que le serveur sait déjà.
@immutable
class ReportableMission {
  const ReportableMission({
    required this.missionId,
    required this.ambulanceId,
    required this.ambulanceLabel,
    required this.ambulanceRegistration,
    required this.callerName,
    required this.address,
    required this.departureTime,
    required this.prefill,
  });

  final String missionId;
  final String ambulanceId;
  final String ambulanceLabel;
  final String ambulanceRegistration;
  final String callerName;
  final String? address;
  final DateTime departureTime;
  final Map<String, Object?> prefill;

  factory ReportableMission.fromJson(Map<String, Object?> json) => ReportableMission(
    missionId: json['missionId']! as String,
    ambulanceId: json['ambulanceId']! as String,
    ambulanceLabel: json['ambulanceLabel']! as String,
    ambulanceRegistration: json['ambulanceRegistration']! as String,
    callerName: json['callerName']! as String,
    address: json['address'] as String?,
    departureTime: DateTime.parse(json['departureTime']! as String).toLocal(),
    prefill: {
      for (final key in const [
        'missionId',
        'ambulanceId',
        'crewMembersSummary',
        'destinationHospital',
        'departureTime',
        'arrivalPatientTime',
        'patientPickupTime',
        'hospitalArrivalTime',
        'completionTime',
      ])
        key: json[key],
      'interventionDate': json['departureTime'],
    },
  );
}

/// Rapport d'intervention.
///
/// Une quarantaine de champs cliniques : ils restent dans [data], sous le nom exact de l'API,
/// et le formulaire les modifie sans les recopier un par un.
@immutable
class InterventionReport {
  const InterventionReport(this.data);

  final Map<String, Object?> data;

  String get id => data['id']! as String;
  String get interventionId => data['interventionId']! as String;
  bool get isSubmitted => data['status'] == 'SUBMITTED';
  String? get patientName => data['patientName'] as String?;
  String? get incidentType => data['incidentType'] as String?;
  String? get emergencyLevel => data['emergencyLevel'] as String?;
  String? get ambulanceRegistration => data['ambulanceRegistration'] as String?;
  VictimStatus get victimStatus =>
      VictimStatus.values.firstWhere((s) => s.code == data['victimStatus'], orElse: () => VictimStatus.alive);
  DateTime get interventionDate => time('interventionDate')!;

  DateTime? time(String key) => data[key] == null ? null : DateTime.parse(data[key]! as String).toLocal();
}

/// Listes proposées dans la fiche (référentiel du SAMU repris du module E6).
abstract final class ReportChoices {
  static const genders = ['Homme', 'Femme', 'Inconnu'];
  static const incidents = [
    'Accident de la voie publique',
    'Détresse respiratoire aiguë',
    'Malaise cardiaque ou douleur thoracique',
    'Traumatisme ou chute grave',
    'AVC ou trouble neurologique',
    'Brûlure ou intoxication',
    'Accident domestique ou du travail',
    'Autre urgence médicale',
  ];
  static const emergencyLevels = [
    'P1 · Urgence vitale',
    'P2 · Urgence absolue',
    'P3 · Urgence relative',
  ];
  static const consciousness = [
    'Conscient et orienté',
    'Obnubilé ou confus',
    'Somnolent',
    'Coma (Glasgow ≤ 8)',
    'Agité ou désorienté',
    'Arrêt cardiorespiratoire',
  ];
  static const pupils = [
    'Isocores et réactives',
    'Mydriase bilatérale fixe',
    'Myosis bilatéral serré',
    'Anisocorie',
    'Aréactives',
  ];
  static const airways = [
    'Libres, ventilation spontanée',
    'Libres sous oxygène',
    'Canule de Guedel',
    'Intubation orotrachéale',
    'Masque laryngé ou VNI',
    'Obstruction ou arrêt respiratoire',
  ];
}
