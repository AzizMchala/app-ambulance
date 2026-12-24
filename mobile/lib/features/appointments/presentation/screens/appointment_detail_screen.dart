import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/content_frame.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/appointment.dart';
import '../appointments_paths.dart';
import '../controllers/appointment_detail_controller.dart';
import '../widgets/appointment_qr_card.dart';
import '../widgets/appointment_status_style.dart';
import '../widgets/cancel_appointment_dialog.dart';

class AppointmentDetailScreen extends ConsumerWidget {
  const AppointmentDetailScreen({super.key, required this.appointmentId});

  final int appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final detailAsync = ref.watch(appointmentDetailControllerProvider(appointmentId));

    return Scaffold(
      appBar: AppBar(
        title: Text('Rendez-vous n° $appointmentId'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref
                .read(appointmentDetailControllerProvider(appointmentId).notifier)
                .refresh();
          },
          child: switch (detailAsync) {
            AsyncData<Appointment>(:final value) => _buildDetailContent(context, ref, value),
            AsyncError(:final error) => ErrorView(
                message: failureMessage(
                  l,
                  error is AppFailure ? error : UnexpectedFailure(error),
                ),
                onRetry: () => ref
                    .read(appointmentDetailControllerProvider(appointmentId).notifier)
                    .refresh(),
              ),
            _ => const LoadingView(label: 'Chargement des détails du rendez-vous…'),
          },
        ),
      ),
    );
  }

  Widget _buildDetailContent(BuildContext context, WidgetRef ref, Appointment appointment) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final toneColors = statusToneColors(context, appointment.status.tone);
    final dateStr = Formatters.date(appointment.appointmentDate);

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.x10),
      children: [
        ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpace.x4),

              // Carte de statut principal
              AppCard(
                color: toneColors.background,
                child: Row(
                  children: [
                    IconBadge(
                      icon: appointment.status.icon,
                      background: c.surface,
                      foreground: toneColors.foreground,
                    ),
                    const SizedBox(width: AppSpace.x4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            appointment.status.headline,
                            style: context.text.titleMedium!.copyWith(
                              color: toneColors.foreground,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Dernière mise à jour : ${Formatters.relative(l, appointment.updatedAt)}',
                            style: context.text.bodySmall!.copyWith(
                              color: toneColors.foreground.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.x6),
              AppointmentQrCard(appointment: appointment),

              const SizedBox(height: AppSpace.x6),
              SectionLabel('Établissement & Date'),
              AppCard(
                child: Column(
                  children: [
                    InfoRow(label: 'Hôpital', value: appointment.hospitalName),
                    const Divider(),
                    InfoRow(label: 'Service', value: appointment.department),
                    const Divider(),
                    InfoRow(label: 'Date', value: dateStr),
                    const Divider(),
                    InfoRow(label: 'Créneau', value: appointment.timeSlot),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.x6),
              SectionLabel('Détails de la demande'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InfoRow(label: 'N° de référence', value: '#${appointment.id}'),
                    const Divider(),
                    InfoRow(
                      label: 'Date d\'envoi',
                      value: Formatters.relative(l, appointment.createdAt),
                    ),
                    const Divider(),
                    const SizedBox(height: AppSpace.x2),
                    Text('Motif de la consultation :', style: context.text.bodyMedium),
                    const SizedBox(height: AppSpace.x1),
                    Text(
                      appointment.reason,
                      style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w500),
                    ),
                    if (appointment.additionalInfo != null &&
                        appointment.additionalInfo!.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.x4),
                      Text('Informations complémentaires :', style: context.text.bodyMedium),
                      const SizedBox(height: AppSpace.x1),
                      Text(
                        appointment.additionalInfo!,
                        style: context.text.bodyMedium,
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.x6),
              SectionLabel('Réponse de l\'établissement'),
              AppCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      PhosphorIconsLight.chatTeardropText,
                      color: appointment.decisionMessage != null ? c.action : c.inkMuted,
                      size: 24,
                    ),
                    const SizedBox(width: AppSpace.x3),
                    Expanded(
                      child: Text(
                        appointment.decisionMessage ??
                            'Aucun message d\'information supplémentaire pour le moment.',
                        style: context.text.bodyMedium!.copyWith(
                          fontStyle: appointment.decisionMessage == null
                              ? FontStyle.italic
                              : FontStyle.normal,
                          color: appointment.decisionMessage == null ? c.inkMuted : c.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.x8),

              // Actions contextuelles
              if (appointment.isCancellable) ...[
                AppButton(
                  label: 'Demander une modification',
                  icon: PhosphorIconsLight.pencilSimpleLine,
                  variant: AppButtonVariant.primary,
                  onPressed: () => context.push(AppointmentsPaths.requestModification(appointment.id)),
                ),
                const SizedBox(height: AppSpace.x3),
              ],

              if (appointment.isEditable) ...[
                AppButton(
                  label: 'Modification rapide (Directe)',
                  icon: PhosphorIconsLight.pencilSimple,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => context.push(AppointmentsPaths.edit(appointment.id)),
                ),
                const SizedBox(height: AppSpace.x3),
              ],

              if (appointment.isCancellable) ...[
                AppButton(
                  label: 'Annuler ce rendez-vous',
                  icon: PhosphorIconsLight.xCircle,
                  variant: AppButtonVariant.danger,
                  onPressed: () async {
                    final confirm = await CancelAppointmentDialog.show(
                      context,
                      hospitalName: appointment.hospitalName,
                      dateStr: dateStr,
                    );
                    if (confirm == true) {
                      try {
                        await ref
                            .read(
                                appointmentDetailControllerProvider(appointmentId).notifier)
                            .cancelAppointment();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Le rendez-vous a été annulé.'),
                              backgroundColor: Colors.orange,
                            ),
                          );
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                failureMessage(
                                  l,
                                  e is AppFailure ? e : UnexpectedFailure(e),
                                ),
                              ),
                              backgroundColor: c.danger,
                            ),
                          );
                        }
                      }
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
