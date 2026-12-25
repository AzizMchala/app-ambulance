import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/failure_messages.dart';
import '../../../core/theme/widgets.dart';
import '../../../core/utils/formatters.dart';
import '../../../l10n/app_localizations.dart';
import '../data/report_repository.dart';
import '../domain/intervention_report.dart';
import 'reports_paths.dart';

/// Missions à documenter, puis brouillons et rapports transmis.
class ReportsTab extends ConsumerWidget {
  const ReportsTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final missions = ref.watch(pendingMissionsProvider);
    final reports = ref.watch(reportListProvider);
    final error = missions.error ?? reports.error;

    void reload() {
      ref.invalidate(pendingMissionsProvider);
      ref.invalidate(reportListProvider);
    }

    if (error != null && !(missions.hasValue && reports.hasValue)) {
      return ErrorView(
        message: failureMessage(l, error is AppFailure ? error : UnexpectedFailure(error)),
        onRetry: reload,
      );
    }
    if (!missions.hasValue || !reports.hasValue) return const LoadingView();
    final todo = missions.requireValue;
    final all = reports.requireValue;

    return RefreshIndicator(
      onRefresh: () async {
        reload();
        await ref.read(reportListProvider.future).then((_) {}, onError: (_) {});
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: AppSpace.x5, bottom: AppSpace.x10),
        children: [
          if (todo.isEmpty && all.isEmpty)
            const MessageView(
              icon: Icons.assignment_outlined,
              title: 'Aucun rapport',
              body: 'Une mission apparaît ici dès que l’ambulance est partie.',
            ),
          ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (todo.isNotEmpty) const SectionLabel('À rédiger'),
                for (final m in todo) _MissionCard(mission: m),
                for (final (title, submitted) in const [('Brouillons', false), ('Transmis à l’hôpital', true)])
                  if (all.any((r) => r.isSubmitted == submitted)) ...[
                    Padding(padding: const EdgeInsets.only(top: AppSpace.x4), child: SectionLabel(title)),
                    for (final r in all)
                      if (r.isSubmitted == submitted) _ReportCard(report: r),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MissionCard extends StatelessWidget {
  const _MissionCard({required this.mission});

  final ReportableMission mission;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x3),
      child: AppCard(
        color: context.colors.actionTint,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(mission.address ?? 'Position GPS du patient', style: context.text.titleLarge),
            const SizedBox(height: AppSpace.x1),
            Text(
              'Alerte de ${mission.callerName}\n${mission.ambulanceLabel} · départ le '
              '${Formatters.date(mission.departureTime)} à ${Formatters.time(mission.departureTime)}',
              style: context.text.bodyMedium!.copyWith(color: context.colors.inkSoft),
            ),
            const SizedBox(height: AppSpace.x4),
            AppButton(
              label: 'Rédiger le rapport',
              compact: true,
              expand: false,
              onPressed: () => context.push(ReportsPaths.create, extra: mission),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final InterventionReport report;

  @override
  Widget build(BuildContext context) {
    final date = report.interventionDate;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.x3),
      child: AppCard(
        onTap: () => context.push(ReportsPaths.detail(report.id)),
        borderSide: BorderSide(color: context.colors.line),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(report.patientName ?? 'Patient non identifié', style: context.text.titleLarge),
                ),
                StatusPill(
                  label: report.isSubmitted ? 'Transmis' : 'Brouillon',
                  tone: report.isSubmitted ? StatusTone.success : StatusTone.warning,
                ),
              ],
            ),
            const SizedBox(height: AppSpace.x1),
            Text(report.incidentType ?? 'Motif à préciser', style: context.text.bodyMedium),
            const SizedBox(height: AppSpace.x2),
            Text(
              '${report.interventionId} · ${Formatters.date(date)} à ${Formatters.time(date)}',
              style: context.text.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
