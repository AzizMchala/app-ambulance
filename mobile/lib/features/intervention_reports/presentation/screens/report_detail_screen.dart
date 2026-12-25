import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/report_repository.dart';
import '../../domain/intervention_report.dart';
import '../reports_paths.dart';

class ReportDetailScreen extends ConsumerWidget {
  const ReportDetailScreen({super.key, required this.id});

  final String id;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Supprimer ce brouillon ?',
      body: 'La saisie sera perdue. La mission reviendra dans la liste à rédiger.',
      confirmLabel: 'Supprimer',
      cancelLabel: 'Garder',
      danger: true,
    );
    if (!ok) return;
    try {
      await ref.read(reportRepositoryProvider).deleteDraft(id);
      ref.invalidate(reportListProvider);
      ref.invalidate(pendingMissionsProvider);
      if (context.mounted) context.pop();
    } on AppFailure catch (f) {
      if (context.mounted) AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), f), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(reportProvider(id));
    final report = async.value;
    final error = async.error;
    return Scaffold(
      appBar: AppBar(
        title: Text(report?.interventionId ?? 'Rapport'),
        actions: [
          if (report != null && !report.isSubmitted)
            IconButton(
              tooltip: 'Supprimer le brouillon',
              onPressed: () => _delete(context, ref),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      bottomNavigationBar: report == null || report.isSubmitted
          ? null
          : SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: AppButton(label: 'Continuer la rédaction', onPressed: () => context.push(ReportsPaths.edit(id))),
            ),
      body: report != null
          ? _Body(report)
          : error != null
          ? ErrorView(
              message: failureMessage(
                AppLocalizations.of(context),
                error is AppFailure ? error : UnexpectedFailure(error),
              ),
              onRetry: () => ref.invalidate(reportProvider(id)),
            )
          : const LoadingView(),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.report);

  final InterventionReport report;

  @override
  Widget build(BuildContext context) {
    final d = report.data;
    String? unit(String key, String suffix) => d[key] == null ? null : '${d[key]} $suffix'.trim();
    String? at(String key) {
      final t = report.time(key);
      return t == null ? null : '${Formatters.time(t)}, ${Formatters.date(t)}';
    }

    final deceased = report.victimStatus != VictimStatus.alive;
    String yesNo(String key) => d[key] == true ? 'Oui' : 'Non';
    final sections = <String, Map<String, Object?>>{
      'Patient': {
        'Nom': report.patientName,
        'Âge': unit('patientAge', 'ans'),
        'Genre': d['patientGender'],
        'Antécédents': d['medicalHistory'],
        'État': report.victimStatus.label,
      },
      'Situation': {
        'Motif': report.incidentType,
        'Priorité': report.emergencyLevel,
        'Synthèse': d['briefDescription'],
        'Observations': d['observations'],
      },
      'Bilan': {
        'Conscience': d['consciousnessState'],
        'Pupilles': d['pupilsState'],
        'Voies aériennes': d['airwayStatus'],
        'Douleur': unit('painScoreEVA', '/ 10'),
        'Tension': d['bloodPressure'],
        'Pouls': unit('heartRate', 'bpm'),
        'SpO₂': unit('oxygenSaturation', '%'),
        'Glasgow': unit('glasgowScore', '/ 15'),
        'Glycémie': unit('bloodGlucose', 'g/L'),
        'Température': unit('temperature', '°C'),
      },
      if (deceased)
        'Constat de décès': {
          'Médecin': d['deathConfirmedByDoctor'],
          'Heure': at('deathConfirmationTime'),
          'Police avisée': yesNo('policeNotified'),
          'Obstacle médico-légal': yesNo('medicoLegalObstacle'),
          'Destination du corps': d['bodyDestination'],
        },
      'Prise en charge': {
        'Soins': d['actionsPerformed'],
        'Médicaments': d['medicationsAdministered'],
        'Hôpital': d['destinationHospital'],
        'Service': d['receivingUnit'],
        'État à l’arrivée': d['patientCondition'],
        'Issue': d['outcome'],
        'Transmissions': d['additionalComments'],
      },
      'Mission': {
        'Ambulance': report.ambulanceRegistration,
        'Équipe': d['crewMembersSummary'],
        'Rédigé par': d['authorName'],
        'Départ': at('departureTime'),
        'Sur place': at('arrivalPatientTime'),
        'Départ vers l’hôpital': at('patientPickupTime'),
        'Arrivée à l’hôpital': at('hospitalArrivalTime'),
        'Fin de mission': at('completionTime'),
      },
    };
    return ListView(
      padding: const EdgeInsets.only(top: AppSpace.x3, bottom: AppSpace.x10),
      children: [
        ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InlineNotice(
                tone: report.isSubmitted ? NoticeTone.success : NoticeTone.warning,
                message: report.isSubmitted
                    ? 'Transmis à l’hôpital le ${at('submittedAt')}. Ce rapport ne peut plus être modifié.'
                    : 'Brouillon : l’hôpital peut le lire, mais il n’est pas encore transmis.',
              ),
              for (final MapEntry(key: title, value: rows) in sections.entries)
                if (rows.values.any((v) => v != null)) ...[
                  Padding(padding: const EdgeInsets.only(top: AppSpace.x6), child: SectionLabel(title)),
                  for (final MapEntry(:key, :value) in rows.entries)
                    if (value != null) InfoRow(label: key, value: '$value'),
                ],
            ],
          ),
        ),
      ],
    );
  }
}
