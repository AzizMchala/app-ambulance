enum ReportStatus {
  draft("Brouillon"),
  submitted("Soumis à l'hôpital");

  final String label;
  const ReportStatus(this.label);

  static ReportStatus fromString(String val) {
    if (val.toUpperCase() == 'SUBMITTED' || val.toUpperCase() == 'SOUMIS') {
      return ReportStatus.submitted;
    }
    return ReportStatus.draft;
  }

  String toServerString() {
    switch (this) {
      case ReportStatus.draft:
        return 'DRAFT';
      case ReportStatus.submitted:
        return 'SUBMITTED';
    }
  }
}

enum VictimStatus {
  alive("Vivant (En prise en charge)"),
  deceasedOnArrival("Décédé à l'arrivée (Constat de décès)"),
  deceasedDuringTransport("Décédé durant le transport");

  final String label;
  const VictimStatus(this.label);

  static VictimStatus fromString(String? val) {
    if (val == null) return VictimStatus.alive;
    final upper = val.toUpperCase();
    if (upper.contains('DECEASED_ARRIVAL') || upper.contains('DÉCÉDÉ À L\'ARRIVÉE') || upper.contains('DECEDE_ARRIVEE')) {
      return VictimStatus.deceasedOnArrival;
    }
    if (upper.contains('DECEASED_TRANSPORT') || upper.contains('DÉCÉDÉ DURANT LE TRANSPORT') || upper.contains('DECEDE_TRANSPORT')) {
      return VictimStatus.deceasedDuringTransport;
    }
    return VictimStatus.alive;
  }

  String toServerString() {
    switch (this) {
      case VictimStatus.alive:
        return 'ALIVE';
      case VictimStatus.deceasedOnArrival:
        return 'DECEASED_ARRIVAL';
      case VictimStatus.deceasedDuringTransport:
        return 'DECEASED_TRANSPORT';
    }
  }
}

class InterventionReport {
  final String id;
  final String interventionId;
  final String? sosId;
  final String ambulanceId;
  final String? ambulanceRegistration;
  final String? crewMembersSummary;
  final ReportStatus status;
  final DateTime interventionDate;

  // Patient Identification & Medical History
  final String? patientName;
  final int? patientAge;
  final String? patientGender;
  final String? medicalHistory;

  // Victim Clinical State & Medico-Legal Status
  final VictimStatus victimStatus;
  final String? consciousnessState; // e.g., 'Conscient', 'Obnubilé', 'Coma (GCS <= 8)', 'Agité'
  final String? pupilsState; // e.g., 'Isocores et réactives', 'Mydriase bilatérale', 'Anisocorie'
  final int? painScoreEVA; // 0 - 10
  final String? airwayStatus; // e.g., 'Spontané', 'Intubation (IOT)', 'Canule Guedel'

  // Medico-Legal / Death Confirmation Fields (if VictimStatus is deceased)
  final String? deathConfirmedByDoctor; // Doctor name or SAMU physician
  final DateTime? deathConfirmationTime; // Official timestamp of death confirmation
  final bool policeNotified; // Forces de l'ordre (Police/Gendarmerie) avisées
  final bool medicoLegalObstacle; // Obstacle Médico-Légal (OML)
  final String? bodyDestination; // e.g., 'Institut Médico-Légal (IML)', 'Chambre Mortuaire'

  // Incident & Trauma Classification
  final String? incidentType; // e.g., 'AVP', 'Malaise Cardiaque', 'Trauma', 'Brûlure', etc.
  final String? emergencyLevel; // e.g., 'P1 - Urgence Vitale', 'P2 - Urgence Absolue', 'P3 - Urgence Relative'

  // Vital Signs (Constantes Vitales)
  final String? bloodPressure; // TAS / TAD (e.g., '120/80 mmHg')
  final int? heartRate; // bpm
  final int? oxygenSaturation; // SatO2 %
  final int? glasgowScore; // GCS 3-15
  final double? bloodGlucose; // g/L
  final double? temperature; // °C

  // Timestamps
  final DateTime? departureTime;
  final DateTime? arrivalPatientTime;
  final DateTime? patientPickupTime;
  final DateTime? hospitalArrivalTime;
  final DateTime? completionTime;

  // Medical & Care Details
  final String? briefDescription;
  final String? observations;
  final String? actionsPerformed;
  final String? medicationsAdministered;
  final String? destinationHospital;
  final String? receivingUnit;
  final String? patientCondition;
  final String? outcome;
  final String? additionalComments;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  const InterventionReport({
    required this.id,
    required this.interventionId,
    this.sosId,
    required this.ambulanceId,
    this.ambulanceRegistration,
    this.crewMembersSummary,
    this.status = ReportStatus.draft,
    required this.interventionDate,
    this.patientName,
    this.patientAge,
    this.patientGender,
    this.medicalHistory,
    this.victimStatus = VictimStatus.alive,
    this.consciousnessState,
    this.pupilsState,
    this.painScoreEVA,
    this.airwayStatus,
    this.deathConfirmedByDoctor,
    this.deathConfirmationTime,
    this.policeNotified = false,
    this.medicoLegalObstacle = false,
    this.bodyDestination,
    this.incidentType,
    this.emergencyLevel,
    this.bloodPressure,
    this.heartRate,
    this.oxygenSaturation,
    this.glasgowScore,
    this.bloodGlucose,
    this.temperature,
    this.departureTime,
    this.arrivalPatientTime,
    this.patientPickupTime,
    this.hospitalArrivalTime,
    this.completionTime,
    this.briefDescription,
    this.observations,
    this.actionsPerformed,
    this.medicationsAdministered,
    this.destinationHospital,
    this.receivingUnit,
    this.patientCondition,
    this.outcome,
    this.additionalComments,
    this.createdAt,
    this.updatedAt,
  });

  bool get isSubmitted => status == ReportStatus.submitted;
  bool get isDeceased => victimStatus == VictimStatus.deceasedOnArrival || victimStatus == VictimStatus.deceasedDuringTransport;

  factory InterventionReport.fromJson(Map<String, dynamic> json) {
    return InterventionReport(
      id: json['id'] ?? '',
      interventionId: json['interventionId'] ?? '',
      sosId: json['sosId'],
      ambulanceId: json['ambulanceId'] ?? '',
      ambulanceRegistration: json['ambulanceRegistration'],
      crewMembersSummary: json['crewMembersSummary'],
      status: json['status'] != null ? ReportStatus.fromString(json['status'].toString()) : ReportStatus.draft,
      interventionDate: json['interventionDate'] != null ? DateTime.parse(json['interventionDate'].toString()) : DateTime.now(),
      patientName: json['patientName'],
      patientAge: json['patientAge'] != null ? int.tryParse(json['patientAge'].toString()) : null,
      patientGender: json['patientGender'],
      medicalHistory: json['medicalHistory'],
      victimStatus: VictimStatus.fromString(json['victimStatus']?.toString()),
      consciousnessState: json['consciousnessState'],
      pupilsState: json['pupilsState'],
      painScoreEVA: json['painScoreEVA'] != null ? int.tryParse(json['painScoreEVA'].toString()) : null,
      airwayStatus: json['airwayStatus'],
      deathConfirmedByDoctor: json['deathConfirmedByDoctor'],
      deathConfirmationTime: json['deathConfirmationTime'] != null ? DateTime.parse(json['deathConfirmationTime'].toString()) : null,
      policeNotified: json['policeNotified'] ?? false,
      medicoLegalObstacle: json['medicoLegalObstacle'] ?? false,
      bodyDestination: json['bodyDestination'],
      incidentType: json['incidentType'],
      emergencyLevel: json['emergencyLevel'],
      bloodPressure: json['bloodPressure'],
      heartRate: json['heartRate'] != null ? int.tryParse(json['heartRate'].toString()) : null,
      oxygenSaturation: json['oxygenSaturation'] != null ? int.tryParse(json['oxygenSaturation'].toString()) : null,
      glasgowScore: json['glasgowScore'] != null ? int.tryParse(json['glasgowScore'].toString()) : null,
      bloodGlucose: json['bloodGlucose'] != null ? double.tryParse(json['bloodGlucose'].toString()) : null,
      temperature: json['temperature'] != null ? double.tryParse(json['temperature'].toString()) : null,
      departureTime: json['departureTime'] != null ? DateTime.parse(json['departureTime'].toString()) : null,
      arrivalPatientTime: json['arrivalPatientTime'] != null ? DateTime.parse(json['arrivalPatientTime'].toString()) : null,
      patientPickupTime: json['patientPickupTime'] != null ? DateTime.parse(json['patientPickupTime'].toString()) : null,
      hospitalArrivalTime: json['hospitalArrivalTime'] != null ? DateTime.parse(json['hospitalArrivalTime'].toString()) : null,
      completionTime: json['completionTime'] != null ? DateTime.parse(json['completionTime'].toString()) : null,
      briefDescription: json['briefDescription'],
      observations: json['observations'],
      actionsPerformed: json['actionsPerformed'],
      medicationsAdministered: json['medicationsAdministered'],
      destinationHospital: json['destinationHospital'],
      receivingUnit: json['receivingUnit'],
      patientCondition: json['patientCondition'],
      outcome: json['outcome'],
      additionalComments: json['additionalComments'],
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt'].toString()) : null,
      updatedAt: json['updatedAt'] != null ? DateTime.parse(json['updatedAt'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'interventionId': interventionId,
      'sosId': sosId,
      'ambulanceId': ambulanceId,
      'ambulanceRegistration': ambulanceRegistration,
      'crewMembersSummary': crewMembersSummary,
      'status': status.toServerString(),
      'interventionDate': interventionDate.toIso8601String(),
      'patientName': patientName,
      'patientAge': patientAge,
      'patientGender': patientGender,
      'medicalHistory': medicalHistory,
      'victimStatus': victimStatus.toServerString(),
      'consciousnessState': consciousnessState,
      'pupilsState': pupilsState,
      'painScoreEVA': painScoreEVA,
      'airwayStatus': airwayStatus,
      'deathConfirmedByDoctor': deathConfirmedByDoctor,
      'deathConfirmationTime': deathConfirmationTime?.toIso8601String(),
      'policeNotified': policeNotified,
      'medicoLegalObstacle': medicoLegalObstacle,
      'bodyDestination': bodyDestination,
      'incidentType': incidentType,
      'emergencyLevel': emergencyLevel,
      'bloodPressure': bloodPressure,
      'heartRate': heartRate,
      'oxygenSaturation': oxygenSaturation,
      'glasgowScore': glasgowScore,
      'bloodGlucose': bloodGlucose,
      'temperature': temperature,
      'departureTime': departureTime?.toIso8601String(),
      'arrivalPatientTime': arrivalPatientTime?.toIso8601String(),
      'patientPickupTime': patientPickupTime?.toIso8601String(),
      'hospitalArrivalTime': hospitalArrivalTime?.toIso8601String(),
      'completionTime': completionTime?.toIso8601String(),
      'briefDescription': briefDescription,
      'observations': observations,
      'actionsPerformed': actionsPerformed,
      'medicationsAdministered': medicationsAdministered,
      'destinationHospital': destinationHospital,
      'receivingUnit': receivingUnit,
      'patientCondition': patientCondition,
      'outcome': outcome,
      'additionalComments': additionalComments,
    };
  }

  InterventionReport copyWith({
    String? id,
    String? interventionId,
    String? sosId,
    String? ambulanceId,
    String? ambulanceRegistration,
    String? crewMembersSummary,
    ReportStatus? status,
    DateTime? interventionDate,
    String? patientName,
    int? patientAge,
    String? patientGender,
    String? medicalHistory,
    VictimStatus? victimStatus,
    String? consciousnessState,
    String? pupilsState,
    int? painScoreEVA,
    String? airwayStatus,
    String? deathConfirmedByDoctor,
    DateTime? deathConfirmationTime,
    bool? policeNotified,
    bool? medicoLegalObstacle,
    String? bodyDestination,
    String? incidentType,
    String? emergencyLevel,
    String? bloodPressure,
    int? heartRate,
    int? oxygenSaturation,
    int? glasgowScore,
    double? bloodGlucose,
    double? temperature,
    DateTime? departureTime,
    DateTime? arrivalPatientTime,
    DateTime? patientPickupTime,
    DateTime? hospitalArrivalTime,
    DateTime? completionTime,
    String? briefDescription,
    String? observations,
    String? actionsPerformed,
    String? medicationsAdministered,
    String? destinationHospital,
    String? receivingUnit,
    String? patientCondition,
    String? outcome,
    String? additionalComments,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return InterventionReport(
      id: id ?? this.id,
      interventionId: interventionId ?? this.interventionId,
      sosId: sosId ?? this.sosId,
      ambulanceId: ambulanceId ?? this.ambulanceId,
      ambulanceRegistration: ambulanceRegistration ?? this.ambulanceRegistration,
      crewMembersSummary: crewMembersSummary ?? this.crewMembersSummary,
      status: status ?? this.status,
      interventionDate: interventionDate ?? this.interventionDate,
      patientName: patientName ?? this.patientName,
      patientAge: patientAge ?? this.patientAge,
      patientGender: patientGender ?? this.patientGender,
      medicalHistory: medicalHistory ?? this.medicalHistory,
      victimStatus: victimStatus ?? this.victimStatus,
      consciousnessState: consciousnessState ?? this.consciousnessState,
      pupilsState: pupilsState ?? this.pupilsState,
      painScoreEVA: painScoreEVA ?? this.painScoreEVA,
      airwayStatus: airwayStatus ?? this.airwayStatus,
      deathConfirmedByDoctor: deathConfirmedByDoctor ?? this.deathConfirmedByDoctor,
      deathConfirmationTime: deathConfirmationTime ?? this.deathConfirmationTime,
      policeNotified: policeNotified ?? this.policeNotified,
      medicoLegalObstacle: medicoLegalObstacle ?? this.medicoLegalObstacle,
      bodyDestination: bodyDestination ?? this.bodyDestination,
      incidentType: incidentType ?? this.incidentType,
      emergencyLevel: emergencyLevel ?? this.emergencyLevel,
      bloodPressure: bloodPressure ?? this.bloodPressure,
      heartRate: heartRate ?? this.heartRate,
      oxygenSaturation: oxygenSaturation ?? this.oxygenSaturation,
      glasgowScore: glasgowScore ?? this.glasgowScore,
      bloodGlucose: bloodGlucose ?? this.bloodGlucose,
      temperature: temperature ?? this.temperature,
      departureTime: departureTime ?? this.departureTime,
      arrivalPatientTime: arrivalPatientTime ?? this.arrivalPatientTime,
      patientPickupTime: patientPickupTime ?? this.patientPickupTime,
      hospitalArrivalTime: hospitalArrivalTime ?? this.hospitalArrivalTime,
      completionTime: completionTime ?? this.completionTime,
      briefDescription: briefDescription ?? this.briefDescription,
      observations: observations ?? this.observations,
      actionsPerformed: actionsPerformed ?? this.actionsPerformed,
      medicationsAdministered: medicationsAdministered ?? this.medicationsAdministered,
      destinationHospital: destinationHospital ?? this.destinationHospital,
      receivingUnit: receivingUnit ?? this.receivingUnit,
      patientCondition: patientCondition ?? this.patientCondition,
      outcome: outcome ?? this.outcome,
      additionalComments: additionalComments ?? this.additionalComments,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
