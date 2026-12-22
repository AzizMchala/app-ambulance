import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/widgets/section_card.dart';
import '../providers/report_provider.dart';
import '../../domain/models/intervention_report.dart';
import '../../../crew_management/presentation/providers/crew_provider.dart';

class ReportFormScreen extends ConsumerStatefulWidget {
  final String? reportId;

  const ReportFormScreen({super.key, this.reportId});

  @override
  ConsumerState<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends ConsumerState<ReportFormScreen> {
  final _formKey = GlobalKey<FormState>();

  // Mission Controllers
  late TextEditingController _interventionIdCtrl;
  late TextEditingController _sosIdCtrl;
  late TextEditingController _ambulanceIdCtrl;
  late TextEditingController _crewSummaryCtrl;

  // Patient Identification
  late TextEditingController _patientNameCtrl;
  late TextEditingController _patientAgeCtrl;
  late TextEditingController _medicalHistoryCtrl;
  String _selectedGender = 'Homme';

  // Victim Status & Clinical State
  VictimStatus _victimStatus = VictimStatus.alive;
  String _selectedConsciousness = 'Conscient et orienté';
  String _selectedPupils = 'Isocores et réactives';
  int _painEVA = 0;
  String _selectedAirway = 'Libres (Spontané)';

  // Medico-Legal & Death Confirmation (if deceased)
  late TextEditingController _deathDoctorCtrl;
  DateTime? _deathConfirmationTime;
  bool _policeNotified = false;
  bool _medicoLegalObstacle = false;
  late TextEditingController _bodyDestinationCtrl;

  // Incident & Classification
  String _selectedIncidentType = 'Accident de la Voie Publique (AVP)';
  String _selectedEmergencyLevel = 'P2 - Urgence Absolue (Prise en charge rapide)';

  // Vital Signs Controllers
  late TextEditingController _bpCtrl; // TAS/TAD
  late TextEditingController _hrCtrl; // FC
  late TextEditingController _satCtrl; // SatO2
  late TextEditingController _glasgowCtrl; // GCS
  late TextEditingController _glucoseCtrl; // Glycémie
  late TextEditingController _tempCtrl; // Température

  // Medical & Care Controllers
  late TextEditingController _briefDescCtrl;
  late TextEditingController _observationsCtrl;
  late TextEditingController _actionsCtrl;
  late TextEditingController _medicationsCtrl;
  late TextEditingController _hospitalCtrl;
  late TextEditingController _receivingUnitCtrl;
  late TextEditingController _patientConditionCtrl;
  late TextEditingController _outcomeCtrl;
  late TextEditingController _additionalCommentsCtrl;

  DateTime _interventionDate = DateTime.now();
  DateTime? _departureTime;
  DateTime? _arrivalPatientTime;
  DateTime? _patientPickupTime;
  DateTime? _hospitalArrivalTime;
  DateTime? _completionTime;

  bool _isSaving = false;
  InterventionReport? _existingReport;

  final List<String> _incidentTypes = [
    'Accident de la Voie Publique (AVP)',
    'Détresse Respiratoire Aiguë',
    'Malaise Cardiaque / Douleur Thoracique',
    'Traumatisme / Chute Grave',
    'AVC / Trouble Neurologique',
    'Brûlure / Intoxication',
    'Accident Domestique / Travail',
    'Autre Urgence Médicale',
  ];

  final List<String> _emergencyLevels = [
    'P1 - Urgence Vitale (Pronostic engagé)',
    'P2 - Urgence Absolue (Prise en charge rapide)',
    'P3 - Urgence Relative (État stable)',
  ];

  final List<String> _consciousnessStates = [
    'Conscient et orienté',
    'Obnubilé / Confus',
    'Somnolent / Stupeur',
    'Coma (GCS ≤ 8)',
    'Agité / Désorienté',
    'Arrêt Cardiorespiratoire (ACR)',
  ];

  final List<String> _pupilStates = [
    'Isocores et réactives',
    'Mydriase bilatérale fixe',
    'Myosis bilatéral serré',
    'Anisocorie (Asymétriques)',
    'Aréactives',
  ];

  final List<String> _airwayOptions = [
    'Libres (Spontané)',
    'Libres (Spontané sous O2)',
    'Canule de Guedel',
    'Intubation Oro-Trachéale (IOT)',
    'Masque Laryngé / VNI',
    'Obstruction / Arrêt Respiratoire',
  ];

  @override
  void initState() {
    super.initState();
    _interventionIdCtrl = TextEditingController(text: 'INT-${DateTime.now().year}-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    _sosIdCtrl = TextEditingController(text: 'SOS-${DateTime.now().millisecondsSinceEpoch.toString().substring(8)}');
    _ambulanceIdCtrl = TextEditingController(text: 'amb-101');
    _crewSummaryCtrl = TextEditingController();

    _patientNameCtrl = TextEditingController();
    _patientAgeCtrl = TextEditingController();
    _medicalHistoryCtrl = TextEditingController();

    _deathDoctorCtrl = TextEditingController(text: 'Dr. Médecin Régulateur SAMU 15');
    _bodyDestinationCtrl = TextEditingController(text: 'Institut Médico-Légal (IML) / Chambre Mortuaire');

    _bpCtrl = TextEditingController(text: '120/80');
    _hrCtrl = TextEditingController(text: '75');
    _satCtrl = TextEditingController(text: '98');
    _glasgowCtrl = TextEditingController(text: '15');
    _glucoseCtrl = TextEditingController(text: '1.0');
    _tempCtrl = TextEditingController(text: '37.0');

    _briefDescCtrl = TextEditingController();
    _observationsCtrl = TextEditingController();
    _actionsCtrl = TextEditingController();
    _medicationsCtrl = TextEditingController();
    _hospitalCtrl = TextEditingController(text: 'CHU Central - Urgences');
    _receivingUnitCtrl = TextEditingController(text: 'Déchocage / Accueil Urgences');
    _patientConditionCtrl = TextEditingController(text: 'Conscient et stable');
    _outcomeCtrl = TextEditingController(text: 'Transféré aux urgences');
    _additionalCommentsCtrl = TextEditingController();

    if (widget.reportId != null) {
      Future.microtask(() => _loadExistingReport());
    } else {
      Future.microtask(() => _loadDefaultCrewSummary());
    }
  }

  void _loadDefaultCrewSummary() async {
    final ambulanceId = ref.read(selectedAmbulanceIdProvider);
    final crew = await ref.read(ambulanceCrewProvider(ambulanceId).future);
    if (crew.members.isNotEmpty && _crewSummaryCtrl.text.isEmpty) {
      final summary = crew.members.map((m) => '${m.fullName} (${m.role.label})').join(', ');
      setState(() {
        _crewSummaryCtrl.text = summary;
      });
    }
  }

  void _loadExistingReport() async {
    final report = await ref.read(reportRepositoryProvider).getReportById(widget.reportId!);
    setState(() {
      _existingReport = report;
      _interventionIdCtrl.text = report.interventionId;
      _sosIdCtrl.text = report.sosId ?? '';
      _ambulanceIdCtrl.text = report.ambulanceId;
      _crewSummaryCtrl.text = report.crewMembersSummary ?? '';

      _patientNameCtrl.text = report.patientName ?? '';
      _patientAgeCtrl.text = report.patientAge?.toString() ?? '';
      _selectedGender = report.patientGender ?? 'Homme';
      _medicalHistoryCtrl.text = report.medicalHistory ?? '';

      _victimStatus = report.victimStatus;
      if (report.consciousnessState != null && _consciousnessStates.contains(report.consciousnessState)) {
        _selectedConsciousness = report.consciousnessState!;
      }
      if (report.pupilsState != null && _pupilStates.contains(report.pupilsState)) {
        _selectedPupils = report.pupilsState!;
      }
      _painEVA = report.painScoreEVA ?? 0;
      if (report.airwayStatus != null && _airwayOptions.contains(report.airwayStatus)) {
        _selectedAirway = report.airwayStatus!;
      }

      _deathDoctorCtrl.text = report.deathConfirmedByDoctor ?? 'Dr. Médecin SAMU 15';
      _deathConfirmationTime = report.deathConfirmationTime;
      _policeNotified = report.policeNotified;
      _medicoLegalObstacle = report.medicoLegalObstacle;
      _bodyDestinationCtrl.text = report.bodyDestination ?? 'Institut Médico-Légal (IML)';

      if (report.incidentType != null && _incidentTypes.contains(report.incidentType)) {
        _selectedIncidentType = report.incidentType!;
      }
      if (report.emergencyLevel != null && _emergencyLevels.contains(report.emergencyLevel)) {
        _selectedEmergencyLevel = report.emergencyLevel!;
      }

      _bpCtrl.text = report.bloodPressure ?? '120/80';
      _hrCtrl.text = report.heartRate?.toString() ?? '75';
      _satCtrl.text = report.oxygenSaturation?.toString() ?? '98';
      _glasgowCtrl.text = report.glasgowScore?.toString() ?? '15';
      _glucoseCtrl.text = report.bloodGlucose?.toString() ?? '1.0';
      _tempCtrl.text = report.temperature?.toString() ?? '37.0';

      _briefDescCtrl.text = report.briefDescription ?? '';
      _observationsCtrl.text = report.observations ?? '';
      _actionsCtrl.text = report.actionsPerformed ?? '';
      _medicationsCtrl.text = report.medicationsAdministered ?? '';
      _hospitalCtrl.text = report.destinationHospital ?? '';
      _receivingUnitCtrl.text = report.receivingUnit ?? '';
      _patientConditionCtrl.text = report.patientCondition ?? '';
      _outcomeCtrl.text = report.outcome ?? '';
      _additionalCommentsCtrl.text = report.additionalComments ?? '';

      _interventionDate = report.interventionDate;
      _departureTime = report.departureTime;
      _arrivalPatientTime = report.arrivalPatientTime;
      _patientPickupTime = report.patientPickupTime;
      _hospitalArrivalTime = report.hospitalArrivalTime;
      _completionTime = report.completionTime;
    });
  }

  @override
  void dispose() {
    _interventionIdCtrl.dispose();
    _sosIdCtrl.dispose();
    _ambulanceIdCtrl.dispose();
    _crewSummaryCtrl.dispose();
    _patientNameCtrl.dispose();
    _patientAgeCtrl.dispose();
    _medicalHistoryCtrl.dispose();
    _deathDoctorCtrl.dispose();
    _bodyDestinationCtrl.dispose();
    _bpCtrl.dispose();
    _hrCtrl.dispose();
    _satCtrl.dispose();
    _glasgowCtrl.dispose();
    _glucoseCtrl.dispose();
    _tempCtrl.dispose();
    _briefDescCtrl.dispose();
    _observationsCtrl.dispose();
    _actionsCtrl.dispose();
    _medicationsCtrl.dispose();
    _hospitalCtrl.dispose();
    _receivingUnitCtrl.dispose();
    _patientConditionCtrl.dispose();
    _outcomeCtrl.dispose();
    _additionalCommentsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.reportId != null;

    if (_existingReport?.isSubmitted == true) {
      return Scaffold(
        appBar: AppBar(title: const Text('Rapport d\'intervention')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24.0),
            child: Text(
              'Ce rapport a déjà été soumis à l\'hôpital et ne peut plus être modifié.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.red),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Éditer le rapport (Brouillon)' : 'Créer un rapport d\'intervention'),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. General Info & Mission
              SectionCard(
                title: '1. Mission & Équipe',
                icon: Icons.assignment_rounded,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _interventionIdCtrl,
                            decoration: const InputDecoration(labelText: 'ID Intervention *'),
                            validator: (v) => v == null || v.trim().isEmpty ? 'ID Requis' : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _ambulanceIdCtrl,
                            decoration: const InputDecoration(labelText: 'Ambulance *'),
                            validator: (v) => v == null || v.trim().isEmpty ? 'Ambulance requise' : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _sosIdCtrl,
                      decoration: const InputDecoration(labelText: 'ID SOS / Code Mission SAMU'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _crewSummaryCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Composition de l\'équipe *',
                        hintText: 'Chauffeur, Ambulancier, Médecin...',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Équipe requise' : null,
                    ),
                    const SizedBox(height: 12),
                    _DateTimePickerTile(
                      label: 'Date de l\'intervention',
                      value: _interventionDate,
                      onPick: (picked) => setState(() => _interventionDate = picked),
                    ),
                  ],
                ),
              ),

              // 2. Patient Identity & History
              SectionCard(
                title: '2. Identité du Patient & Antécédents',
                icon: Icons.person_rounded,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _patientNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nom & Prénom du Patient',
                        hintText: 'Ex: Jean Valjean (ou Anonyme)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _patientAgeCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Âge (ans)'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue: _selectedGender,
                            decoration: const InputDecoration(labelText: 'Sexe'),
                            items: ['Homme', 'Femme', 'Inconnu'].map((g) {
                              return DropdownMenuItem(value: g, child: Text(g));
                            }).toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _selectedGender = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _medicalHistoryCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Antécédents médicaux / Allergies',
                        hintText: 'Ex: Diabète, HTA, Allergie Pénicilline...',
                      ),
                    ),
                  ],
                ),
              ),

              // 3. STATUT DE LA VICTIME (Vivant vs Décédé)
              SectionCard(
                title: '3. Statut Vitale & État de la Victime',
                icon: Icons.health_and_safety_rounded,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Statut de la victime lors de l\'intervention :',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: VictimStatus.values.map((st) {
                        final isSel = _victimStatus == st;
                        Color btnColor = Colors.green.shade700;
                        if (st == VictimStatus.deceasedOnArrival) btnColor = Colors.red.shade800;
                        if (st == VictimStatus.deceasedDuringTransport) btnColor = Colors.orange.shade800;

                        return ChoiceChip(
                          showCheckmark: false,
                          selected: isSel,
                          selectedColor: btnColor,
                          backgroundColor: btnColor.withValues(alpha: 0.1),
                          label: Text(
                            st.label,
                            style: TextStyle(
                              color: isSel ? Colors.white : btnColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          onSelected: (val) {
                            if (val) {
                              setState(() {
                                _victimStatus = st;
                                if (st == VictimStatus.deceasedOnArrival) {
                                  _patientConditionCtrl.text = 'Décédé à l\'arrivée sur les lieux';
                                  _glasgowCtrl.text = '3';
                                  _bpCtrl.text = '0/0';
                                  _hrCtrl.text = '0';
                                  _satCtrl.text = '0';
                                  _selectedConsciousness = 'Arrêt Cardiorespiratoire (ACR)';
                                  _selectedPupils = 'Mydriase bilatérale fixe';
                                } else if (st == VictimStatus.deceasedDuringTransport) {
                                  _patientConditionCtrl.text = 'Décédé pendant le transport ambulance';
                                  _glasgowCtrl.text = '3';
                                  _bpCtrl.text = '0/0';
                                  _hrCtrl.text = '0';
                                  _satCtrl.text = '0';
                                }
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),

                    // Dynamic Fields based on Victim Status
                    if (_victimStatus != VictimStatus.alive) ...[
                      // SECTION DÉCÈS & MEDICO-LÉGAL
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.gavel_rounded, color: Colors.red.shade800, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Formulaire de Constat de Décès & Médico-Légal',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.red.shade900,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _deathDoctorCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Médecin ayant certifié le décès *',
                                hintText: 'Ex: Dr. Marc Lemoine (SMUR 15)',
                              ),
                              validator: (v) {
                                if (_victimStatus != VictimStatus.alive && (v == null || v.trim().isEmpty)) {
                                  return 'Médecin confirmateur requis';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 12),
                            _DateTimePickerTile(
                              label: 'Heure officielle du constat de décès *',
                              value: _deathConfirmationTime ?? DateTime.now(),
                              onPick: (picked) => setState(() => _deathConfirmationTime = picked),
                            ),
                            const SizedBox(height: 12),
                            SwitchListTile(
                              value: _policeNotified,
                              title: const Text('Forces de l\'ordre notifiées (Police / Gendarmerie)'),
                              subtitle: const Text('Obligatoire en cas d\'AVP ou de mort violente/suspecte'),
                              onChanged: (val) => setState(() => _policeNotified = val),
                            ),
                            SwitchListTile(
                              value: _medicoLegalObstacle,
                              title: const Text('Obstacle Médico-Légal (OML) délivré'),
                              subtitle: const Text('Cocher si le médecin a posé un obstacle médico-légal'),
                              onChanged: (val) => setState(() => _medicoLegalObstacle = val),
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _bodyDestinationCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Destination du corps / Prise en charge mortuaire',
                                hintText: 'Ex: Chambre Mortuaire CHU, Institut Médico-Légal (IML)...',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      // SECTION CLINIQUE POUR VICTIME VIVANTE
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _selectedConsciousness,
                        decoration: const InputDecoration(labelText: 'État de Conscience'),
                        items: _consciousnessStates.map((cs) {
                          return DropdownMenuItem(value: cs, child: Text(cs, overflow: TextOverflow.ellipsis));
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedConsciousness = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _selectedPupils,
                        decoration: const InputDecoration(labelText: 'Réactivité des Pupilles'),
                        items: _pupilStates.map((ps) {
                          return DropdownMenuItem(value: ps, child: Text(ps, overflow: TextOverflow.ellipsis));
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedPupils = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _selectedAirway,
                        decoration: const InputDecoration(labelText: 'Gestion des Voies Aériennes'),
                        items: _airwayOptions.map((aw) {
                          return DropdownMenuItem(value: aw, child: Text(aw, overflow: TextOverflow.ellipsis));
                        }).toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedAirway = v);
                        },
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Text('Niveau de Douleur (Échelle EVA 0 à 10) : ', style: TextStyle(fontWeight: FontWeight.w600)),
                          Text('$_painEVA / 10', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                        ],
                      ),
                      Slider(
                        value: _painEVA.toDouble(),
                        min: 0,
                        max: 10,
                        divisions: 10,
                        label: '$_painEVA',
                        onChanged: (val) => setState(() => _painEVA = val.round()),
                      ),
                    ],
                  ],
                ),
              ),

              // 4. Incident Type & Emergency Classification
              SectionCard(
                title: '4. Classification de l\'Incident & Gravité',
                icon: Icons.warning_amber_rounded,
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selectedIncidentType,
                      decoration: const InputDecoration(labelText: 'Type d\'accident / Motif'),
                      items: _incidentTypes.map((type) {
                        return DropdownMenuItem(
                          value: type,
                          child: Text(type, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedIncidentType = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selectedEmergencyLevel,
                      decoration: const InputDecoration(labelText: 'Niveau de gravité (Triage)'),
                      items: _emergencyLevels.map((lvl) {
                        return DropdownMenuItem(
                          value: lvl,
                          child: Text(lvl, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedEmergencyLevel = v);
                      },
                    ),
                  ],
                ),
              ),

              // 5. Vital Signs (Constantes Vitales)
              SectionCard(
                title: '5. Constantes Vitales (Bilan Clinique)',
                icon: Icons.monitor_heart_rounded,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _bpCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Pression Art. (TAS/TAD)',
                              hintText: '120/80 mmHg',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _hrCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Pouls (FC)',
                              hintText: '75 bpm',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _satCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Sat. en O2',
                              hintText: '98 %',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _glasgowCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Score Glasgow (GCS)',
                              hintText: '3 à 15',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _glucoseCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Glycémie',
                              hintText: '1.05 g/L',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _tempCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Température',
                              hintText: '37.0 °C',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // 6. Medical Care, Interventions & Destination
              SectionCard(
                title: '6. Prise en Charge Médicale & Destination',
                icon: Icons.medical_services_rounded,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _briefDescCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Motif / Synthèse de la situation *',
                        hintText: 'Résumé synthétique des circonstances de l\'accident',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty ? 'Synthèse requise' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _observationsCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Observations cliniques détaillées',
                        hintText: 'Bilan lésionnel, auscultation, traumatismes observés...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _actionsCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Actes & soins effectués',
                        hintText: 'Oxygénothérapie, attelle, collier cervical, VVP...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _medicationsCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Médicaments administrés (Posologie / Voie)',
                        hintText: 'Ex: Paracétamol 1g IVD, Salbutamol 5mg aérosol...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _hospitalCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Hôpital / Morgue Destination',
                              hintText: 'CHU Central / IML',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _receivingUnitCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Service d\'accueil',
                              hintText: 'Déchocage / Mortuaire',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _patientConditionCtrl,
                            decoration: const InputDecoration(
                              labelText: 'État du patient',
                              hintText: 'Stable / Décédé à l\'arrivée...',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _outcomeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Issue / Orientation',
                              hintText: 'Transféré / Mortuaire...',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _additionalCommentsCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Commentaires & transmissions médicales',
                        hintText: 'Transmission médecin régulateur, famille prévenue...',
                      ),
                    ),
                  ],
                ),
              ),

              // 7. Timestamps Section
              SectionCard(
                title: '7. Horodatage Chronologique des Étapes',
                icon: Icons.access_time_filled_rounded,
                child: Column(
                  children: [
                    _DateTimePickerTile(
                      label: 'Heure de départ ambulance',
                      value: _departureTime,
                      onPick: (picked) => setState(() => _departureTime = picked),
                      allowNull: true,
                    ),
                    const SizedBox(height: 8),
                    _DateTimePickerTile(
                      label: 'Arrivée auprès du patient',
                      value: _arrivalPatientTime,
                      onPick: (picked) => setState(() => _arrivalPatientTime = picked),
                      allowNull: true,
                    ),
                    const SizedBox(height: 8),
                    _DateTimePickerTile(
                      label: 'Départ du lieu de l\'intervention',
                      value: _patientPickupTime,
                      onPick: (picked) => setState(() => _patientPickupTime = picked),
                      allowNull: true,
                    ),
                    const SizedBox(height: 8),
                    _DateTimePickerTile(
                      label: 'Arrivée au service hospitalier / mortuaire',
                      value: _hospitalArrivalTime,
                      onPick: (picked) => setState(() => _hospitalArrivalTime = picked),
                      allowNull: true,
                    ),
                    const SizedBox(height: 8),
                    _DateTimePickerTile(
                      label: 'Fin de mission & disponibilité',
                      value: _completionTime,
                      onPick: (picked) => setState(() => _completionTime = picked),
                      allowNull: true,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Actions: Save Draft vs Submit
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isSaving ? null : () => _submitForm(isSubmit: false),
                      icon: const Icon(Icons.save_as_rounded, size: 20),
                      label: const Text(
                        'Enregistrer brouillon',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isSaving ? null : () => _submitForm(isSubmit: true),
                      icon: const Icon(Icons.send_rounded, size: 20),
                      label: const Text(
                        'Soumettre à l\'hôpital',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitForm({required bool isSubmit}) async {
    if (!_formKey.currentState!.validate()) return;

    if (isSubmit) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Soumettre le rapport médical'),
          content: Text(
            _victimStatus != VictimStatus.alive
                ? 'Attention: Il s\'agit d\'un constat de décès. Une fois soumis, ce rapport médical et médico-légal sera définitivement verrouillé. Confirmez-vous ?'
                : 'Attention: Une fois le rapport soumis à l\'hôpital, il est verrouillé pour des raisons de conformité médicale. Confirmez-vous ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Soumettre définitivement'),
            ),
          ],
        ),
      );

      if (confirm != true) return;
    }

    setState(() => _isSaving = true);

    try {
      final report = InterventionReport(
        id: widget.reportId ?? '',
        interventionId: _interventionIdCtrl.text.trim(),
        sosId: _sosIdCtrl.text.trim().isEmpty ? null : _sosIdCtrl.text.trim(),
        ambulanceId: _ambulanceIdCtrl.text.trim(),
        crewMembersSummary: _crewSummaryCtrl.text.trim(),
        status: isSubmit ? ReportStatus.submitted : ReportStatus.draft,
        interventionDate: _interventionDate,
        patientName: _patientNameCtrl.text.trim().isEmpty ? null : _patientNameCtrl.text.trim(),
        patientAge: int.tryParse(_patientAgeCtrl.text.trim()),
        patientGender: _selectedGender,
        medicalHistory: _medicalHistoryCtrl.text.trim().isEmpty ? null : _medicalHistoryCtrl.text.trim(),
        victimStatus: _victimStatus,
        consciousnessState: _selectedConsciousness,
        pupilsState: _selectedPupils,
        painScoreEVA: _painEVA,
        airwayStatus: _selectedAirway,
        deathConfirmedByDoctor: _victimStatus != VictimStatus.alive ? _deathDoctorCtrl.text.trim() : null,
        deathConfirmationTime: _victimStatus != VictimStatus.alive ? (_deathConfirmationTime ?? DateTime.now()) : null,
        policeNotified: _victimStatus != VictimStatus.alive ? _policeNotified : false,
        medicoLegalObstacle: _victimStatus != VictimStatus.alive ? _medicoLegalObstacle : false,
        bodyDestination: _victimStatus != VictimStatus.alive ? _bodyDestinationCtrl.text.trim() : null,
        incidentType: _selectedIncidentType,
        emergencyLevel: _selectedEmergencyLevel,
        bloodPressure: _bpCtrl.text.trim().isEmpty ? null : _bpCtrl.text.trim(),
        heartRate: int.tryParse(_hrCtrl.text.trim()),
        oxygenSaturation: int.tryParse(_satCtrl.text.trim()),
        glasgowScore: int.tryParse(_glasgowCtrl.text.trim()),
        bloodGlucose: double.tryParse(_glucoseCtrl.text.trim()),
        temperature: double.tryParse(_tempCtrl.text.trim()),
        departureTime: _departureTime,
        arrivalPatientTime: _arrivalPatientTime,
        patientPickupTime: _patientPickupTime,
        hospitalArrivalTime: _hospitalArrivalTime,
        completionTime: _completionTime,
        briefDescription: _briefDescCtrl.text.trim().isEmpty ? null : _briefDescCtrl.text.trim(),
        observations: _observationsCtrl.text.trim().isEmpty ? null : _observationsCtrl.text.trim(),
        actionsPerformed: _actionsCtrl.text.trim().isEmpty ? null : _actionsCtrl.text.trim(),
        medicationsAdministered: _medicationsCtrl.text.trim().isEmpty ? null : _medicationsCtrl.text.trim(),
        destinationHospital: _hospitalCtrl.text.trim().isEmpty ? null : _hospitalCtrl.text.trim(),
        receivingUnit: _receivingUnitCtrl.text.trim().isEmpty ? null : _receivingUnitCtrl.text.trim(),
        patientCondition: _patientConditionCtrl.text.trim().isEmpty ? null : _patientConditionCtrl.text.trim(),
        outcome: _outcomeCtrl.text.trim().isEmpty ? null : _outcomeCtrl.text.trim(),
        additionalComments: _additionalCommentsCtrl.text.trim().isEmpty ? null : _additionalCommentsCtrl.text.trim(),
      );

      final notifier = ref.read(reportListNotifierProvider.notifier);
      InterventionReport? result;

      if (isSubmit) {
        result = await notifier.submitReport(report);
      } else {
        result = await notifier.saveDraft(report);
      }

      if (result != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isSubmit ? 'Rapport soumis à l\'hôpital avec succès' : 'Brouillon enregistré avec succès',
            ),
          ),
        );
        Navigator.pop(context);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Une erreur est survenue lors de l\'enregistrement du rapport.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _DateTimePickerTile extends StatelessWidget {
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final bool allowNull;

  const _DateTimePickerTile({
    required this.label,
    required this.value,
    required this.onPick,
    this.allowNull = false,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm', 'fr_FR');

    return InkWell(
      onTap: () async {
        final now = DateTime.now();
        final date = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
        );

        if (date != null && context.mounted) {
          final time = await showTimePicker(
            context: context,
            initialTime: TimeOfDay.fromDateTime(value ?? now),
          );

          if (time != null) {
            final combined = DateTime(
              date.year,
              date.month,
              date.day,
              time.hour,
              time.minute,
            );
            onPick(combined);
          }
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F4F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE0E3E9)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value != null ? dateFormat.format(value!) : 'Non renseigné (Toucher pour choisir)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: value != null ? FontWeight.bold : FontWeight.normal,
                      color: value != null ? Colors.black87 : Colors.grey,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.event_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}
