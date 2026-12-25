import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/models/page_result.dart';
import '../../../../core/theme/widgets.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_status.dart';
import '../appointments_paths.dart';
import '../controllers/hospital_new_requests_controller.dart';
import '../widgets/appointment_filter_sheet.dart';
import '../widgets/appointment_search_bar.dart';
import '../widgets/hospital_appointment_request_card.dart';

class HospitalNewRequestsScreen extends ConsumerWidget {
  const HospitalNewRequestsScreen({super.key, this.hospitalId, this.embedded = false});

  /// `true` dans l'espace équipe, qui a déjà son en-tête.
  final bool embedded;

  final int? hospitalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final filter = ref.watch(hospitalRequestsFilterProvider);
    final filterCtrl = ref.read(hospitalRequestsFilterProvider.notifier);

    final requestsAsync = ref.watch(hospitalNewRequestsControllerProvider(hospitalId));

    return Scaffold(
      appBar: embedded
          ? null
          : AppBar(
              title: const Text('Demandes de rendez-vous'),
              actions: const [AccountMenuButton(), SizedBox(width: AppSpace.x2)],
            ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref
                .read(hospitalNewRequestsControllerProvider(hospitalId).notifier)
                .refresh();
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.x10),
            children: [
              ContentFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpace.x5),
                    Text('Demandes de rendez-vous', style: context.text.headlineMedium),
                    const SizedBox(height: AppSpace.x3),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final (label, icon, path) in const [
                            ('Scanner un pass', Icons.qr_code_scanner_rounded, AppointmentsPaths.scanQr),
                            ('Modifications', Icons.edit_calendar_outlined, AppointmentsPaths.hospitalModifications),
                            ('Horaires', Icons.schedule_rounded, AppointmentsPaths.hospitalSchedule),
                            ('Statistiques', Icons.bar_chart_rounded, AppointmentsPaths.hospitalStatistics),
                            ('Tous', Icons.list_alt_rounded, AppointmentsPaths.hospitalSearch),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: AppSpace.x2),
                              child: ActionChip(
                                avatar: Icon(icon, size: 18, color: context.colors.action),
                                label: Text(label),
                                onPressed: () => context.push(path),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.x4),

                    // Barre de recherche
                    AppointmentSearchBar(
                      initialQuery: filter.search ?? '',
                      onSearchChanged: (q) => filterCtrl.updateSearch(q),
                      onOpenFilterSheet: () {
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          builder: (context) => AppointmentFilterSheet(
                            initialQuery: filter,
                            onApply: (newFilter) {
                              filterCtrl.updateStatus(newFilter.status);
                              filterCtrl.updateSearch(newFilter.search);
                              filterCtrl.updateDate(newFilter.date);
                              filterCtrl.updateDepartment(newFilter.department);
                            },
                            onClear: () => filterCtrl.reset(),
                          ),
                        );
                      },
                      activeFilterCount: filter.activeFilterCount,
                    ),
                    const SizedBox(height: AppSpace.x4),

                    // Filtres par statut
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          FilterChip(
                            label: const Text('En attente'),
                            selected: filter.status == AppointmentStatus.pending,
                            onSelected: (_) => filterCtrl.updateStatus(AppointmentStatus.pending),
                            showCheckmark: false,
                          ),
                          const SizedBox(width: AppSpace.x2),
                          FilterChip(
                            label: const Text('Confirmées'),
                            selected: filter.status == AppointmentStatus.confirmed,
                            onSelected: (_) => filterCtrl.updateStatus(AppointmentStatus.confirmed),
                            showCheckmark: false,
                          ),
                          const SizedBox(width: AppSpace.x2),
                          FilterChip(
                            label: const Text('Refusées'),
                            selected: filter.status == AppointmentStatus.rejected,
                            onSelected: (_) => filterCtrl.updateStatus(AppointmentStatus.rejected),
                            showCheckmark: false,
                          ),
                          const SizedBox(width: AppSpace.x2),
                          FilterChip(
                            label: const Text('Toutes'),
                            selected: filter.status == null,
                            onSelected: (_) => filterCtrl.updateStatus(null),
                            showCheckmark: false,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.x4),

                    switch (requestsAsync) {
                      AsyncData<PageResult<Appointment>>(:final value) =>
                        _buildList(context, ref, value.items),
                      AsyncError(:final error) => ErrorView(
                          message: failureMessage(
                            l,
                            error is AppFailure ? error : UnexpectedFailure(error),
                          ),
                          onRetry: () => ref
                              .read(hospitalNewRequestsControllerProvider(hospitalId).notifier)
                              .refresh(),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.all(AppSpace.x10),
                          child: LoadingView(label: 'Chargement des demandes…'),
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

  Widget _buildList(BuildContext context, WidgetRef ref, List<Appointment> items) {
    if (items.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: Column(
          children: [
            IconBadge(
              icon: Icons.inbox_rounded,
              background: context.colors.surfaceSunken,
              foreground: context.colors.inkMuted,
              size: 56,
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Aucune demande de rendez-vous',
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.x2),
            Text(
              'Toutes les demandes de rendez-vous de cette catégorie ont été traitées.',
              style: context.text.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      children: items.map((appointment) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.x4),
          child: HospitalAppointmentRequestCard(
            appointment: appointment,
            onAccept: () async {
              try {
                await ref
                    .read(hospitalNewRequestsControllerProvider(hospitalId).notifier)
                    .decideAppointment(
                      appointmentId: appointment.id,
                      status: AppointmentStatus.confirmed,
                    );
                if (context.mounted) {
                  AppFeedback.toast(context, 'Rendez-vous accepté avec succès ! Pass QR généré.');
                }
              } catch (e) {
                if (context.mounted) {
                  final l = AppLocalizations.of(context);
                  final msg = failureMessage(l, e is AppFailure ? e : UnexpectedFailure(e));
                  AppFeedback.toast(context, msg, error: true);
                }
              }
            },
            onReject: (reason) async {
              try {
                await ref
                    .read(hospitalNewRequestsControllerProvider(hospitalId).notifier)
                    .decideAppointment(
                      appointmentId: appointment.id,
                      status: AppointmentStatus.rejected,
                      message: reason,
                    );
                if (context.mounted) {
                  AppFeedback.toast(context, 'Demande de rendez-vous refusée.');
                }
              } catch (e) {
                if (context.mounted) {
                  final l = AppLocalizations.of(context);
                  final msg = failureMessage(l, e is AppFailure ? e : UnexpectedFailure(e));
                  AppFeedback.toast(context, msg, error: true);
                }
              }
            },
          ),
        );
      }).toList(),
    );
  }
}
