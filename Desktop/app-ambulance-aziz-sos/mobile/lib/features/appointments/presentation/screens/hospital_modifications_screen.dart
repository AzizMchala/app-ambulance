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
import '../controllers/hospital_modifications_controller.dart';
import '../controllers/modification_form_controller.dart';
import '../widgets/modification_request_card.dart';
import '../widgets/review_modification_sheet.dart';

class HospitalModificationsScreen extends ConsumerWidget {
  const HospitalModificationsScreen({super.key, this.hospitalId});

  final int? hospitalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final pendingAsync = ref.watch(hospitalModificationsControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Demandes de modification'),
        actions: const [
          AccountMenuButton(),
          SizedBox(width: AppSpace.x2),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(hospitalModificationsControllerProvider.notifier).refresh();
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
                      'Validation des modifications',
                      style: context.text.headlineLarge,
                    ),
                    const SizedBox(height: AppSpace.x2),
                    Text(
                      'Examinez les demandes de changement de date ou de créneau soumises par les patients.',
                      style: context.text.bodyMedium,
                    ),
                    const SizedBox(height: AppSpace.x6),
                    switch (pendingAsync) {
                      AsyncData<PageResult<AppointmentModificationRequest>>(:final value) =>
                        _buildList(context, ref, value.items),
                      AsyncError(:final error) => ErrorView(
                          message: failureMessage(
                            l,
                            error is AppFailure ? error : UnexpectedFailure(error),
                          ),
                          onRetry: () => ref
                              .read(hospitalModificationsControllerProvider.notifier)
                              .refresh(),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.all(AppSpace.x10),
                          child: LoadingView(label: 'Chargement des demandes en attente…'),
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

  Widget _buildList(
    BuildContext context,
    WidgetRef ref,
    List<AppointmentModificationRequest> items,
  ) {
    if (items.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: Column(
          children: [
            IconBadge(
              icon: PhosphorIconsLight.checkCircle,
              background: context.colors.successTint,
              foreground: context.colors.success,
              size: 56,
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Aucune demande en attente',
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.x2),
            Text(
              'Toutes les demandes de modification ont été traitées.',
              style: context.text.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      children: items.map((req) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.x3),
          child: ModificationRequestCard(
            request: req,
            isHospitalView: true,
            onReview: () {
              ReviewModificationSheet.show(
                context,
                request: req,
                onConfirm: (approved, responseMessage) async {
                  await ref
                      .read(modificationFormControllerProvider.notifier)
                      .reviewModificationRequest(
                        requestId: req.id,
                        appointmentId: req.appointmentId,
                        approved: approved,
                        hospitalResponse: responseMessage,
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          approved
                              ? 'Demande approuvée. Le rendez-vous a été mis à jour.'
                              : 'Demande refusée. Le rendez-vous d\'origine reste inchangé.',
                        ),
                        backgroundColor: approved ? Colors.green : Colors.orange,
                      ),
                    );
                  }
                },
              );
            },
          ),
        );
      }).toList(),
    );
  }
}
