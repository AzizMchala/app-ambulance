import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/models/page_result.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_filter_query.dart';
import '../appointments_paths.dart';
import '../controllers/hospital_appointment_search_controller.dart';
import '../widgets/appointment_card.dart';
import '../widgets/appointment_filter_sheet.dart';
import '../widgets/appointment_search_bar.dart';

class HospitalAppointmentSearchScreen extends ConsumerWidget {
  const HospitalAppointmentSearchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final filterQuery = ref.watch(hospitalAppointmentFilterProvider);
    final filterCtrl = ref.read(hospitalAppointmentFilterProvider.notifier);
    final searchAsync = ref.watch(hospitalAppointmentSearchControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recherche des rendez-vous'),
        actions: const [
          AccountMenuButton(),
          SizedBox(width: AppSpace.x2),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(hospitalAppointmentSearchControllerProvider.notifier).refresh();
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.x10),
            children: [
              ContentFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpace.x2),
                    Text(
                      'Recherche & Filtres Hôpital',
                      style: context.text.headlineLarge,
                    ),
                    const SizedBox(height: AppSpace.x2),
                    Text(
                      'Recherchez par nom de patient, service médical, créneau ou statut.',
                      style: context.text.bodyMedium,
                    ),
                    const SizedBox(height: AppSpace.x5),

                    // Barre de recherche
                    AppointmentSearchBar(
                      initialQuery: filterQuery.search,
                      activeFilterCount: filterQuery.activeFilterCount,
                      onSearchChanged: (val) {
                        filterCtrl.updateQuery(filterQuery.copyWith(search: val, clearSearch: val.isEmpty));
                      },
                      onOpenFilterSheet: () {
                        AppointmentFilterSheet.show(
                          context,
                          initialQuery: filterQuery,
                          isHospitalView: true,
                          onApply: filterCtrl.updateQuery,
                          onClear: filterCtrl.clearAll,
                        );
                      },
                    ),

                    const SizedBox(height: AppSpace.x6),

                    switch (searchAsync) {
                      AsyncData<PageResult<Appointment>>(:final value) =>
                        _buildResultsList(context, ref, value, filterQuery, filterCtrl),
                      AsyncError(:final error) => ErrorView(
                          message: failureMessage(
                            l,
                            error is AppFailure ? error : UnexpectedFailure(error),
                          ),
                          onRetry: () => ref
                              .read(hospitalAppointmentSearchControllerProvider.notifier)
                              .refresh(),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.all(AppSpace.x10),
                          child: LoadingView(label: 'Recherche des rendez-vous hospitaliers…'),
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

  Widget _buildResultsList(
    BuildContext context,
    WidgetRef ref,
    PageResult<Appointment> result,
    AppointmentFilterQuery filterQuery,
    HospitalAppointmentFilterController filterCtrl,
  ) {
    final items = result.items;

    if (items.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: Column(
          children: [
            IconBadge(
              icon: Icons.search_off_rounded,
              background: context.colors.surfaceSunken,
              foreground: context.colors.inkMuted,
              size: 56,
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Aucun rendez-vous trouvé',
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.x2),
            Text(
              'Aucun rendez-vous ne correspond aux critères de recherche actuels.',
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
            '${result.totalElements} résultat${result.totalElements > 1 ? 's' : ''} trouvé${result.totalElements > 1 ? 's' : ''}',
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
