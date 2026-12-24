import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/status_badge.dart';
import '../providers/report_provider.dart';

class ReportDetailScreen extends ConsumerWidget {
  final String reportId;

  const ReportDetailScreen({super.key, required this.reportId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reportAsync = ref.watch(reportDetailProvider(reportId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Détails du rapport médical'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.refresh(reportDetailProvider(reportId)),
          ),
        ],
      ),
      body: reportAsync.when(
        loading: () => const LoadingIndicator(message: 'Chargement du rapport médical...'),
        error: (err, stack) => ErrorStateView(
          message: err.toString(),
          onRetry: () => ref.refresh(reportDetailProvider(reportId)),
        ),
        data: (report) {
          final dateFormat = DateFormat('dd/MM/yyyy HH:mm', 'fr_FR');

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Banner
                Card(
                  color: report.isDeceased
                      ? const Color(0xFFFFEBEE)
                      : report.isSubmitted
                          ? const Color(0xFFE8F5E9)
                          : const Color(0xFFFFF3E0),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                'Intervention #${report.interventionId}',
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: report.isSubmitted
                                  ? StatusBadge.submitted()
                                  : StatusBadge.draft(),
                            ),
                          ],
                        ),
                        if (report.isDeceased) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.red.shade100,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade400),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.sentiment_very_dissatisfied_rounded, size: 18, color: Colors.red.shade900),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'STATUT : ${report.victimStatus.label}',
                                    style: TextStyle(fontSize: 12, color: Colors.red.shade900, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (report.isSubmitted) ...[
                          const SizedBox(height: 8),
                          const Row(
                            children: [
                              Icon(Icons.lock_outline_rounded, size: 16, color: Colors.green),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Rapport médical certifié et verrouillé après soumission à l\'hôpital.',
                                  style: TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 1. General & Mission Info
                SectionCard(
                  title: 'Informations Générales & Mission',
                  icon: Icons.info_outline_rounded,
                  child: Column(
                    children: [
                      _DetailItem(label: 'ID Intervention', value: report.interventionId),
                      _DetailItem(label: 'Ambulance', value: report.ambulanceRegistration ?? report.ambulanceId),
                      _DetailItem(label: 'Code Mission SOS / SAMU', value: report.sosId ?? 'N/A'),
                      _DetailItem(
                        label: 'Équipe d\'intervention',
                        value: report.crewMembersSummary ?? 'Équipe non spécifiée',
                      ),
                      _DetailItem(
                        label: 'Date de l\'intervention',
                        value: dateFormat.format(report.interventionDate),
                      ),
                    ],
                  ),
                ),

                // 2. Patient Demographics & Medico-Legal / Clinical Status
                SectionCard(
                  title: 'Patient, État Clinique & Statut',
                  icon: Icons.person_outline_rounded,
                  child: Column(
                    children: [
                      _DetailItem(label: 'Identité du patient', value: report.patientName ?? 'Non renseigné / Anonyme'),
                      _DetailItem(
                        label: 'Âge & Sexe',
                        value: '${report.patientAge != null ? "${report.patientAge} ans" : "Âge non précisé"} - Sexe: ${report.patientGender ?? "Inconnu"}',
                      ),
                      _DetailItem(
                        label: 'Antécédents & Allergies',
                        value: report.medicalHistory ?? 'Aucun antécédent particulier signalé',
                      ),
                      _DetailItem(
                        label: 'Statut Vitale / Issue',
                        value: report.victimStatus.label,
                      ),
                      if (report.consciousnessState != null)
                        _DetailItem(label: 'État de Conscience', value: report.consciousnessState!),
                      if (report.pupilsState != null)
                        _DetailItem(label: 'Réactivité Pupilles', value: report.pupilsState!),
                      if (report.airwayStatus != null)
                        _DetailItem(label: 'Voies Aériennes', value: report.airwayStatus!),
                      if (report.painScoreEVA != null && !report.isDeceased)
                        _DetailItem(label: 'Échelle Douleur (EVA)', value: '${report.painScoreEVA} / 10'),
                    ],
                  ),
                ),

                // Medico-Legal Death Confirmation Section (if deceased)
                if (report.isDeceased)
                  SectionCard(
                    title: 'Constat de Décès & Cadre Médico-Légal',
                    icon: Icons.gavel_rounded,
                    child: Column(
                      children: [
                        _DetailItem(
                          label: 'Médecin confirmateur',
                          value: report.deathConfirmedByDoctor ?? 'Dr. Médecin SAMU 15',
                        ),
                        _DetailItem(
                          label: 'Heure du constat officiel',
                          value: report.deathConfirmationTime != null ? dateFormat.format(report.deathConfirmationTime!) : 'Constat à l\'arrivée',
                        ),
                        _DetailItem(
                          label: 'Forces de l\'ordre notifiées',
                          value: report.policeNotified ? 'Oui (Police / Gendarmerie prévenues sur place)' : 'Non requis',
                        ),
                        _DetailItem(
                          label: 'Obstacle Médico-Légal (OML)',
                          value: report.medicoLegalObstacle ? 'OUI - Obstacle Médico-Légal posé' : 'NON - Pas d\'obstacle médico-légal',
                        ),
                        _DetailItem(
                          label: 'Prise en charge du corps',
                          value: report.bodyDestination ?? 'Institut Médico-Légal (IML) / Chambre mortuaire',
                        ),
                      ],
                    ),
                  ),

                // 3. Incident Type & Gravity Classification
                SectionCard(
                  title: 'Type d\'Incident & Niveau de Gravité',
                  icon: Icons.warning_amber_rounded,
                  child: Column(
                    children: [
                      _DetailItem(label: 'Type d\'incident / Motif', value: report.incidentType ?? 'Accident / Urgence Médicale'),
                      _DetailItem(label: 'Niveau de gravité (Triage)', value: report.emergencyLevel ?? 'P2 - Urgence Absolue'),
                    ],
                  ),
                ),

                // 4. Vital Signs (Constantes Vitales)
                SectionCard(
                  title: 'Constantes Vitales (Bilan Clinique)',
                  icon: Icons.monitor_heart_outlined,
                  child: Column(
                    children: [
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          _VitalBadge(
                            label: 'Pression Art.',
                            value: report.bloodPressure ?? '120/80',
                            unit: 'mmHg',
                            icon: Icons.speed_rounded,
                            color: Colors.blue.shade700,
                          ),
                          _VitalBadge(
                            label: 'Pouls (FC)',
                            value: '${report.heartRate ?? 75}',
                            unit: 'bpm',
                            icon: Icons.favorite_rounded,
                            color: Colors.red.shade700,
                          ),
                          _VitalBadge(
                            label: 'SatO2',
                            value: '${report.oxygenSaturation ?? 98}',
                            unit: '%',
                            icon: Icons.air_rounded,
                            color: Colors.teal.shade700,
                          ),
                          _VitalBadge(
                            label: 'Glasgow (GCS)',
                            value: '${report.glasgowScore ?? 15}',
                            unit: '/15',
                            icon: Icons.psychology_rounded,
                            color: Colors.purple.shade700,
                          ),
                          _VitalBadge(
                            label: 'Glycémie',
                            value: '${report.bloodGlucose ?? 1.0}',
                            unit: 'g/L',
                            icon: Icons.bloodtype_rounded,
                            color: Colors.orange.shade800,
                          ),
                          _VitalBadge(
                            label: 'Température',
                            value: '${report.temperature ?? 37.0}',
                            unit: '°C',
                            icon: Icons.thermostat_rounded,
                            color: Colors.indigo.shade700,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // 5. Medical Details & Care
                SectionCard(
                  title: 'Prise en Charge Médicale & Destination',
                  icon: Icons.medical_services_outlined,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _DetailItem(
                        label: 'Motif / Synthèse',
                        value: report.briefDescription ?? 'Non renseigné',
                      ),
                      _DetailItem(
                        label: 'Observations cliniques',
                        value: report.observations ?? 'Aucune observation enregistrée',
                      ),
                      _DetailItem(
                        label: 'Actes & Soins effectués',
                        value: report.actionsPerformed ?? 'Aucun acte particulier',
                      ),
                      _DetailItem(
                        label: 'Médicaments administrés',
                        value: report.medicationsAdministered ?? 'Aucun médicament administré',
                      ),
                      _DetailItem(
                        label: 'Hôpital & Service d\'accueil',
                        value: '${report.destinationHospital ?? "CHU Central"} (${report.receivingUnit ?? "Urgences"})',
                      ),
                      _DetailItem(
                        label: 'État du patient / Orientation',
                        value: '${report.patientCondition ?? "Stable"} - ${report.outcome ?? ""}',
                      ),
                      if (report.additionalComments != null)
                        _DetailItem(
                          label: 'Commentaires & Transmissions',
                          value: report.additionalComments!,
                        ),
                    ],
                  ),
                ),

                // 6. Timestamps
                SectionCard(
                  title: 'Horodatage Chronologique',
                  icon: Icons.timer_outlined,
                  child: Column(
                    children: [
                      _DetailItem(
                        label: 'Départ ambulance',
                        value: report.departureTime != null ? dateFormat.format(report.departureTime!) : 'Non renseigné',
                      ),
                      _DetailItem(
                        label: 'Arrivée sur les lieux',
                        value: report.arrivalPatientTime != null ? dateFormat.format(report.arrivalPatientTime!) : 'Non renseigné',
                      ),
                      _DetailItem(
                        label: 'Prise en charge patient',
                        value: report.patientPickupTime != null ? dateFormat.format(report.patientPickupTime!) : 'Non renseigné',
                      ),
                      _DetailItem(
                        label: 'Arrivée à l\'hôpital / morgue',
                        value: report.hospitalArrivalTime != null ? dateFormat.format(report.hospitalArrivalTime!) : 'Non renseigné',
                      ),
                      _DetailItem(
                        label: 'Fin de mission',
                        value: report.completionTime != null ? dateFormat.format(report.completionTime!) : 'Non renseigné',
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Footer Actions (Full CRUD Support)
                if (!report.isSubmitted) ...[
                  ElevatedButton.icon(
                    onPressed: () => context.push('/reports/edit/${report.id}'),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Modifier le brouillon'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Supprimer le rapport brouillon'),
                          content: Text('Voulez-vous supprimer le rapport de l\'intervention #${report.interventionId} ?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Annuler'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Supprimer'),
                            ),
                          ],
                        ),
                      );

                      if (confirm == true && context.mounted) {
                        await ref.read(reportListNotifierProvider.notifier).deleteReport(report.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Rapport brouillon supprimé avec succès')),
                          );
                          Navigator.pop(context);
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                    label: const Text('Supprimer le brouillon', style: TextStyle(color: Colors.red)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red, width: 1.5),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                OutlinedButton.icon(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Retour à la liste'),
                ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  final String label;
  final String value;

  const _DetailItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VitalBadge extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;

  const _VitalBadge({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 10, color: Colors.grey.shade700, fontWeight: FontWeight.w600),
              ),
              RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: value,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
                    ),
                    TextSpan(
                      text: ' $unit',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.normal, color: color),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
