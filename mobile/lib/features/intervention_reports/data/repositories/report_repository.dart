import 'package:dio/dio.dart';
import 'package:projet/core/errors/app_failure.dart';
import '../../domain/models/intervention_report.dart';

abstract class IReportRepository {
  Future<List<InterventionReport>> getAllReports({ReportStatus? status});
  Future<InterventionReport> getReportById(String id);
  Future<InterventionReport?> getReportByInterventionId(String interventionId);
  Future<InterventionReport> createReport(InterventionReport report);
  Future<InterventionReport> updateReport(InterventionReport report);
  Future<void> deleteReport(String id);
  Future<InterventionReport> submitReport(String id);
}

class ReportRepository implements IReportRepository {
  final Dio dio;

  // Initial realistic mock database for emergency medical accident reports
  final List<InterventionReport> _mockReports = [
    InterventionReport(
      id: 'rep-001',
      interventionId: 'INT-2026-001',
      sosId: 'SOS-9912',
      ambulanceId: 'amb-101',
      ambulanceRegistration: 'AMB-101-FR',
      crewMembersSummary: 'Jean Dupont (Chauffeur), Claire Martin (Ambulancier), Dr. Marc Lemoine (Médecin)',
      status: ReportStatus.submitted,
      interventionDate: DateTime.now().subtract(const Duration(days: 1)),
      patientName: 'Robert Duval',
      patientAge: 48,
      patientGender: 'Homme',
      medicalHistory: 'Hypertension artérielle, Asthme connu',
      victimStatus: VictimStatus.alive,
      consciousnessState: 'Conscient et orienté',
      pupilsState: 'Isocores et réactives',
      painScoreEVA: 4,
      airwayStatus: 'Libres (Spontané sous O2)',
      incidentType: 'Détresse Respiratoire Aiguë',
      emergencyLevel: 'P1 - Urgence Vitale',
      bloodPressure: '145/92',
      heartRate: 110,
      oxygenSaturation: 88,
      glasgowScore: 15,
      bloodGlucose: 1.15,
      temperature: 37.2,
      departureTime: DateTime.now().subtract(const Duration(days: 1, hours: 2)),
      arrivalPatientTime: DateTime.now().subtract(const Duration(days: 1, hours: 1, minutes: 45)),
      patientPickupTime: DateTime.now().subtract(const Duration(days: 1, hours: 1, minutes: 30)),
      hospitalArrivalTime: DateTime.now().subtract(const Duration(days: 1, hours: 1)),
      completionTime: DateTime.now().subtract(const Duration(days: 1, minutes: 45)),
      briefDescription: 'Prise en charge d\'un patient de 48 ans présentant une crise d\'asthme sévère avec cyanose des lèvres.',
      observations: 'Patient en position assise, tirage intercostal marqué, sifflements bilatéraux à l\'auscultation. SatO2 initiale à 88% à l\'air ambiant.',
      actionsPerformed: 'Mise sous oxygénothérapie au masque à haute concentration (12 L/min), pose VVP 18G, nébulisation de Salbutamol.',
      medicationsAdministered: 'Salbutamol 5mg (Aérosol), Méthylprednisolone 80mg IVD',
      destinationHospital: 'Centre Hospitalier Universitaire (CHU Central)',
      receivingUnit: 'Déchocage / Réanimation Urgences',
      patientCondition: 'Stabilisé sous oxygène (SatO2 96%)',
      outcome: 'Transféré en secteur de déchocage sous surveillance médicale continue.',
      additionalComments: 'Famille prévenue par le SAMU 15. Transmission orale effectuée au Dr. Benali (Senior Urgences).',
      createdAt: DateTime.now().subtract(const Duration(days: 1)),
    ),
  ];

  ReportRepository(this.dio);

  @override
  Future<List<InterventionReport>> getAllReports({ReportStatus? status}) async {
    try {
      final response = await dio.get(
        '/reports',
        queryParameters: status != null ? {'status': status.toServerString()} : null,
      );
      final list = response.data as List;
      return list.map((j) => InterventionReport.fromJson(j)).toList();
    } catch (_) {
      if (status != null) {
        return List.unmodifiable(_mockReports.where((r) => r.status == status));
      }
      return List.unmodifiable(_mockReports);
    }
  }

  @override
  Future<InterventionReport> getReportById(String id) async {
    try {
      final response = await dio.get('/reports/$id');
      return InterventionReport.fromJson(response.data);
    } catch (_) {
      return _mockReports.firstWhere(
        (r) => r.id == id,
        orElse: () => throw const AppFailure("Rapport introuvable"),
      );
    }
  }

  @override
  Future<InterventionReport?> getReportByInterventionId(String interventionId) async {
    try {
      final response = await dio.get('/reports/mission/$interventionId');
      return InterventionReport.fromJson(response.data);
    } catch (_) {
      try {
        return _mockReports.firstWhere((r) => r.interventionId == interventionId);
      } catch (_) {
        return null;
      }
    }
  }

  @override
  Future<InterventionReport> createReport(InterventionReport report) async {
    final newRep = report.copyWith(
      id: report.id.isEmpty ? 'rep-${DateTime.now().millisecondsSinceEpoch}' : report.id,
      createdAt: report.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    try {
      await dio.post('/reports', data: newRep.toJson());
      _mockReports.insert(0, newRep);
      return newRep;
    } catch (_) {
      _mockReports.insert(0, newRep);
      return newRep;
    }
  }

  @override
  Future<InterventionReport> updateReport(InterventionReport report) async {
    final updatedRep = report.copyWith(updatedAt: DateTime.now());

    try {
      await dio.put('/reports/${updatedRep.id}', data: updatedRep.toJson());
    } catch (_) {}

    final idx = _mockReports.indexWhere((r) => r.id == updatedRep.id);
    if (idx != -1) {
      if (_mockReports[idx].isSubmitted && updatedRep.status != ReportStatus.draft) {
        throw const AppFailure("Le rapport a déjà été soumis à l'hôpital et ne peut plus être modifié.");
      }
      _mockReports[idx] = updatedRep;
    } else {
      _mockReports.insert(0, updatedRep);
    }
    return updatedRep;
  }

  @override
  Future<void> deleteReport(String id) async {
    try {
      await dio.delete('/reports/$id');
    } catch (_) {}

    _mockReports.removeWhere((r) => r.id == id);
  }

  @override
  Future<InterventionReport> submitReport(String id) async {
    try {
      await dio.post('/reports/$id/submit');
    } catch (_) {}

    final idx = _mockReports.indexWhere((r) => r.id == id);
    if (idx != -1) {
      _mockReports[idx] = _mockReports[idx].copyWith(status: ReportStatus.submitted, updatedAt: DateTime.now());
      return _mockReports[idx];
    }
    throw const AppFailure("Rapport non trouvé pour la soumission.");
  }
}
