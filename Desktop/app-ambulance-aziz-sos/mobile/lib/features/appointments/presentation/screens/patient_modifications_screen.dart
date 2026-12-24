import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/models/page_result.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../domain/entities/appointment_modification_request.dart';
import '../controllers/patient_modifications_controller.dart';
import '../widgets/modification_request_card.dart';

class PatientModificationsScreen extends ConsumerStatefulWidget {
  const PatientModificationsScreen({super.key});

  @override
  ConsumerState<PatientModificationsScreen> createState() => _PatientModificationsScreenState();
}

class _PatientModificationsScreenState extends ConsumerState<PatientModificationsScreen> {
  ModificationStatus? _selectedFilter;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final modificationsAsync = ref.watch(patientModificationsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes demandes de modification'),
        actions: const [
          AccountMenuButton(),
          SizedBox(width: AppSpace.x2),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(patientModificationsControllerProvider.notifier).refresh();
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
                      'Suivi des modifications',
                      style: context.text.headlineLarge,
                    ),
                    const SizedBox(height: AppSpace.x2),
                    Text(
                      'Retrouvez ci-dessous l\'historique et le statut de vos demandes de modification soumises aux hôpitaux.',
                      style: context.text.bodyMedium,
                    ),
                    const SizedBox(height: AppSpace.x6),
                    _buildFilterChips(c),
                    const SizedBox(height: AppSpace.x4),
                    switch (modificationsAsync) {
                      AsyncData<PageResult<AppointmentModificationRequest>>(:final value) =>
                        _buildModificationsList(context, value.items),
                      AsyncError(:final error) => ErrorView(
                          message: failureMessage(
                            l,
                            error is AppFailure ? error : UnexpectedFailure(error),
                          ),
                          onRetry: () => ref
                              .read(patientModificationsControllerProvider.notifier)
                              .refresh(),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.all(AppSpace.x10),
                          child: LoadingView(label: 'Chargement de vos demandes…'),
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

  Widget _buildFilterChips(AppColors c) {
    final filters = <({ModificationStatus? status, String label})>[
      (status: null, label: 'Toutes'),
      (status: ModificationStatus.pending, label: 'En attente'),
      (status: ModificationStatus.approved, label: 'Approuvées'),
      (status: ModificationStatus.rejected, label: 'Refusées'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedFilter == f.status;
          return Padding(
            padding: const EdgeInsets.only(right: AppSpace.x2),
            child: ChoiceChip(
              label: Text(f.label),
              selected: isSelected,
              onSelected: (_) => setState(() => _selectedFilter = f.status),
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
        }).toList(),
      ),
    );
  }

  Widget _buildModificationsList(
    BuildContext context,
    List<AppointmentModificationRequest> items,
  ) {
    final filtered = _selectedFilter == null
        ? items
        : items.where((m) => m.status == _selectedFilter).toList();

    if (filtered.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: Column(
          children: [
            IconBadge(
              icon: PhosphorIconsLight.folderDashed,
              background: context.colors.surfaceSunken,
              foreground: context.colors.inkMuted,
              size: 56,
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Aucune demande de modification',
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.x2),
            Text(
              _selectedFilter == null
                  ? 'Vous n\'avez actuellement aucune demande de modification enregistrée.'
                  : 'Aucune demande avec ce statut.',
              style: context.text.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      children: filtered.map((req) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.x3),
          child: ModificationRequestCard(request: req),
        );
      }).toList(),
    );
  }
}
