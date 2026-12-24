import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../domain/entities/hospital_statistics.dart';
import '../controllers/hospital_statistics_controller.dart';
import '../widgets/monthly_appointments_chart.dart';
import '../widgets/statistics_card.dart';
import '../widgets/status_breakdown_card.dart';

class HospitalStatisticsDashboardScreen extends ConsumerWidget {
  const HospitalStatisticsDashboardScreen({super.key, this.hospitalId});

  final int? hospitalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final selectedYear = ref.watch(selectedYearProvider);

    final statsAsync = ref.watch(
      hospitalStatisticsControllerProvider((hospitalId: hospitalId, year: selectedYear)),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tableau de bord statistique'),
        actions: const [
          AccountMenuButton(),
          SizedBox(width: AppSpace.x2),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref
                .read(
                  hospitalStatisticsControllerProvider((hospitalId: hospitalId, year: selectedYear))
                      .notifier,
                )
                .refresh();
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.x10),
            children: [
              ContentFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpace.x2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Statistiques d\'activité',
                                style: context.text.headlineLarge,
                              ),
                              const SizedBox(height: AppSpace.x1),
                              Text(
                                'Analyse de l\'activité hospitalière et suivi des demandes de rendez-vous.',
                                style: context.text.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        IconButton.outlined(
                          tooltip: 'Actualiser',
                          icon: const Icon(Icons.refresh_rounded),
                          onPressed: () {
                            ref
                                .read(
                                  hospitalStatisticsControllerProvider(
                                    (hospitalId: hospitalId, year: selectedYear),
                                  ).notifier,
                                )
                                .refresh();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.x6),

                    switch (statsAsync) {
                      AsyncData<HospitalStatistics>(:final value) =>
                        _buildDashboardContent(context, ref, value, selectedYear, c),
                      AsyncError(:final error) => ErrorView(
                          message: failureMessage(
                            l,
                            error is AppFailure ? error : UnexpectedFailure(error),
                          ),
                          onRetry: () => ref
                              .read(
                                hospitalStatisticsControllerProvider(
                                  (hospitalId: hospitalId, year: selectedYear),
                                ).notifier,
                              )
                              .refresh(),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.all(AppSpace.x10),
                          child: LoadingView(label: 'Calcul des statistiques hospitalières…'),
                        ),
                    },
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardContent(
    BuildContext context,
    WidgetRef ref,
    HospitalStatistics stats,
    int selectedYear,
    AppColors c,
  ) {
    if (stats.totalAppointments == 0) {
      return Column(
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x8),
            child: Column(
              children: [
                IconBadge(
                  icon: PhosphorIconsLight.chartBar,
                  background: c.surfaceSunken,
                  foreground: c.inkMuted,
                  size: 56,
                ),
                const SizedBox(height: AppSpace.x4),
                Text(
                  'Aucune donnée pour l\'année $selectedYear',
                  style: context.text.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.x2),
                Text(
                  'Aucun rendez-vous n\'a été enregistré pour cet établissement sur l\'année sélectionnée.',
                  style: context.text.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x6),
          MonthlyAppointmentsChart(
            breakdown: stats.monthlyBreakdown,
            selectedYear: selectedYear,
            onYearChanged: (year) {
              ref.read(selectedYearProvider.notifier).selectYear(year);
            },
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 4 Cartes de statistiques principales
        Row(
          children: [
            Expanded(
              child: StatisticsCard(
                title: 'Total RDV',
                count: '${stats.totalAppointments}',
                icon: PhosphorIconsLight.calendarCheck,
                background: c.surfaceSunken,
                foreground: c.ink,
                subtitle: '$selectedYear',
              ),
            ),
            const SizedBox(width: AppSpace.x3),
            Expanded(
              child: StatisticsCard(
                title: 'Confirmés',
                count: '${stats.confirmedAppointments}',
                icon: PhosphorIconsLight.checkCircle,
                background: c.successTint,
                foreground: c.success,
                subtitle: '${stats.confirmedPercentage.toStringAsFixed(1)}% du total',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.x3),
        Row(
          children: [
            Expanded(
              child: StatisticsCard(
                title: 'En attente',
                count: '${stats.pendingAppointments}',
                icon: PhosphorIconsLight.clock,
                background: c.warningTint,
                foreground: c.warning,
                subtitle: '${stats.pendingPercentage.toStringAsFixed(1)}% du total',
              ),
            ),
            const SizedBox(width: AppSpace.x3),
            Expanded(
              child: StatisticsCard(
                title: 'Annulés',
                count: '${stats.cancelledAppointments}',
                icon: PhosphorIconsLight.xCircle,
                background: c.dangerTint,
                foreground: c.onDangerTint,
                subtitle: '${stats.cancelledPercentage.toStringAsFixed(1)}% du total',
              ),
            ),
          ],
        ),

        const SizedBox(height: AppSpace.x6),

        // Graphique Mensuel à 12 barres
        MonthlyAppointmentsChart(
          breakdown: stats.monthlyBreakdown,
          selectedYear: selectedYear,
          onYearChanged: (year) {
            ref.read(selectedYearProvider.notifier).selectYear(year);
          },
        ),

        const SizedBox(height: AppSpace.x6),

        // Statistiques complémentaires (Mois pic, Moyenne, Répartition)
        StatusBreakdownCard(stats: stats),
      ],
    );
  }
}
