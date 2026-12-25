import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/models/page_result.dart';
import '../../../../core/theme/app_button.dart';
import '../../../../core/theme/app_card.dart';
import '../../../../core/theme/content_frame.dart';
import '../../../../core/theme/module_header.dart';
import '../../../../core/theme/state_views.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_filter_query.dart';
import '../../domain/entities/appointment_status.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../appointments_paths.dart';
import '../controllers/appointment_list_controller.dart';
import '../providers/appointment_filter_provider.dart';
import '../widgets/appointment_card.dart';
import '../widgets/appointment_filter_sheet.dart';
import '../widgets/appointment_search_bar.dart';

class AppointmentHomeScreen extends ConsumerWidget {
  const AppointmentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final filterQuery = ref.watch(appointmentFilterProvider);
    final filterCtrl = ref.read(appointmentFilterProvider.notifier);
    final listAsync = ref.watch(appointmentListControllerProvider);

    return Scaffold(
      body: SafeArea(
        top: false,
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(appointmentListControllerProvider.notifier).refresh();
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.x10),
            children: [
              const ModuleHeader(
                title: 'Mes rendez-vous',
                subtitle: 'Demandez un créneau et suivez la réponse de l’hôpital.',
                actions: [NotificationBellButton(), AccountMenuButton()],
              ),
              ContentFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpace.x5),
                    AppButton(
                      label: 'Prendre un rendez-vous',
                      icon: Icons.edit_calendar_outlined,
                      onPressed: () => context.push(AppointmentsPaths.create),
                    ),
                    const SizedBox(height: AppSpace.x2),
                    AppButton(
                      label: 'Mes demandes de modification',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => context.push(AppointmentsPaths.myModifications),
                    ),
                    const SizedBox(height: AppSpace.x3),

                    // Recherche et filtres
                    AppointmentSearchBar(
                      initialQuery: filterQuery.search,
                      activeFilterCount: filterQuery.activeFilterCount,
                      onSearchChanged: filterCtrl.setSearch,
                      onOpenFilterSheet: () {
                        AppointmentFilterSheet.show(
                          context,
                          initialQuery: filterQuery,
                          onApply: filterCtrl.updateQuery,
                          onClear: filterCtrl.clearAll,
                        );
                      },
                    ),

                    const SizedBox(height: AppSpace.x4),
                    _buildFilterChips(context, filterQuery, filterCtrl, c),
                    const SizedBox(height: AppSpace.x4),

                    switch (listAsync) {
                      AsyncData<PageResult<Appointment>>(:final value) =>
                        _buildAppointmentsList(context, ref, value, filterQuery, filterCtrl),
                      AsyncError(:final error) => ErrorView(
                          message: failureMessage(
                            l,
                            error is AppFailure ? error : UnexpectedFailure(error),
                          ),
                          onRetry: () =>
                              ref.read(appointmentListControllerProvider.notifier).refresh(),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.all(AppSpace.x10),
                          child: LoadingView(label: 'Recherche de vos rendez-vous…'),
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

  Widget _buildFilterChips(
    BuildContext context,
    AppointmentFilterQuery filterQuery,
    AppointmentFilterController filterCtrl,
    AppColors c,
  ) {
    final statusFilters = <({AppointmentStatus? status, String label})>[
      (status: null, label: 'Tous'),
      (status: AppointmentStatus.pending, label: 'En attente'),
      (status: AppointmentStatus.confirmed, label: 'Confirmés'),
      (status: AppointmentStatus.rejected, label: 'Refusés'),
      (status: AppointmentStatus.cancelled, label: 'Annulés'),
      (status: AppointmentStatus.completed, label: 'Terminés'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ...statusFilters.map((f) {
            final isSelected = filterQuery.status == f.status;
            return Padding(
              padding: const EdgeInsets.only(right: AppSpace.x2),
              child: ChoiceChip(
                label: Text(f.label),
                selected: isSelected,
                onSelected: (_) => filterCtrl.setStatus(f.status),
                selectedColor: c.action,
                labelStyle: context.text.labelMedium!.copyWith(
                  color: isSelected ? c.onAction : c.ink,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
                backgroundColor: c.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  side: BorderSide(color: isSelected ? c.action : c.line),
                ),
                showCheckmark: false,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAppointmentsList(
    BuildContext context,
    WidgetRef ref,
    PageResult<Appointment> result,
    AppointmentFilterQuery filterQuery,
    AppointmentFilterController filterCtrl,
  ) {
    final items = result.items;

    if (items.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: Column(
          children: [
            IconBadge(
              icon: Icons.search_rounded,
              background: context.colors.surfaceSunken,
              foreground: context.colors.inkMuted,
              size: 56,
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Aucun rendez-vous ne correspond',
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.x2),
            Text(
              filterQuery.isEmpty
                  ? 'Vous n\'avez actuellement aucune demande ou rendez-vous enregistré.'
                  : 'Essayez de modifier ou de réinitialiser vos filtres de recherche.',
              style: context.text.bodyMedium,
              textAlign: TextAlign.center,
            ),
            if (!filterQuery.isEmpty) ...[
              const SizedBox(height: AppSpace.x6),
              AppButton(
                label: 'Réinitialiser les filtres',
                variant: AppButtonVariant.secondary,
                expand: false,
                onPressed: filterCtrl.clearAll,
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.x3),
          child: Text(
            '${result.totalElements} rendez-vous trouvé${result.totalElements > 1 ? 's' : ''}',
            style: context.text.labelMedium!.copyWith(color: context.colors.inkMuted),
          ),
        ),
        ...items.map((appointment) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.x3),
            child: AppointmentCard(
              appointment: appointment,
              onTap: () => context.push(AppointmentsPaths.detail(appointment.id)),
            ),
          );
        }),
      ],
    );
  }
}
