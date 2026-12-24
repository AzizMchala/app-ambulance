import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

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
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_draft.dart';
import '../controllers/appointment_detail_controller.dart';
import '../controllers/appointment_form_controller.dart';
import '../providers/appointment_providers.dart';
import '../widgets/ambient_light_badge.dart';
import '../widgets/time_slot_picker.dart';

class AppointmentEditScreen extends ConsumerStatefulWidget {
  const AppointmentEditScreen({super.key, required this.appointmentId});

  final int appointmentId;

  @override
  ConsumerState<AppointmentEditScreen> createState() => _AppointmentEditScreenState();
}

class _AppointmentEditScreenState extends ConsumerState<AppointmentEditScreen> {
  Appointment? _appointment;
  DateTime? _selectedDate;
  String? _selectedTimeSlot;
  late final TextEditingController _reasonController;
  late final TextEditingController _additionalInfoController;
  Map<String, String> _validationErrors = {};
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController();
    _additionalInfoController = TextEditingController();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _additionalInfoController.dispose();
    super.dispose();
  }

  void _initFromAppointment(Appointment appt) {
    if (_initialized) return;
    _appointment = appt;
    _selectedDate = appt.appointmentDate;
    _selectedTimeSlot = appt.timeSlot;
    _reasonController.text = appt.reason;
    _additionalInfoController.text = appt.additionalInfo ?? '';
    _initialized = true;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
      locale: const Locale('fr'),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _selectedTimeSlot = null;
        _validationErrors.remove('appointmentDate');
        _validationErrors.remove('timeSlot');
      });
    }
  }

  void _submit() {
    final l = AppLocalizations.of(context);
    setState(() => _validationErrors = {});

    final errors = <String, String>{};
    if (_selectedDate == null) {
      errors['appointmentDate'] = 'Veuillez choisir une date.';
    }
    if (_selectedTimeSlot == null || _selectedTimeSlot!.isEmpty) {
      errors['timeSlot'] = 'Veuillez sélectionner un créneau horaire.';
    }
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      errors['reason'] = 'Veuillez préciser le motif de consultation.';
    } else if (reason.length < 5) {
      errors['reason'] = 'Le motif doit contenir au moins 5 caractères.';
    }

    if (errors.isNotEmpty) {
      setState(() => _validationErrors = errors);
      return;
    }

    showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Enregistrer les modifications ?'),
        content: Text(
          'Voulez-vous modifier votre rendez-vous pour le ${Formatters.date(_selectedDate!)} à $_selectedTimeSlot ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (confirmed == true && _appointment != null) {
        final draft = AppointmentDraft(
          hospitalId: _appointment!.hospitalId,
          hospitalName: _appointment!.hospitalName,
          department: _appointment!.department,
          appointmentDate: _selectedDate!,
          timeSlot: _selectedTimeSlot!,
          reason: _reasonController.text.trim(),
          additionalInfo: _additionalInfoController.text.trim().isEmpty
              ? null
              : _additionalInfoController.text.trim(),
        );

        try {
          await ref
              .read(appointmentFormControllerProvider.notifier)
              .updateAppointment(widget.appointmentId, draft);

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Votre rendez-vous a été mis à jour.'),
                backgroundColor: Colors.green,
              ),
            );
            context.pop();
          }
        } catch (e) {
          if (e is ValidationFailure) {
            setState(() => _validationErrors = e.fields);
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;

    final detailAsync = ref.watch(appointmentDetailControllerProvider(widget.appointmentId));
    final formState = ref.watch(appointmentFormControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Modifier le rendez-vous n° ${widget.appointmentId}'),
      ),
      body: SafeArea(
        child: switch (detailAsync) {
          AsyncData<Appointment>(:final value) => _buildForm(context, ref, value, c, formState),
          AsyncError(:final error) => ErrorView(
              message: failureMessage(
                l,
                error is AppFailure ? error : UnexpectedFailure(error),
              ),
              onRetry: () => ref
                  .read(appointmentDetailControllerProvider(widget.appointmentId).notifier)
                  .refresh(),
            ),
          _ => const LoadingView(label: 'Chargement des données du rendez-vous…'),
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    WidgetRef ref,
    Appointment appt,
    AppColors c,
    AsyncValue<Appointment?> formState,
  ) {
    _initFromAppointment(appt);

    if (!appt.isEditable) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.x6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 48, color: c.inkMuted),
              const SizedBox(height: AppSpace.x4),
              Text(
                'Ce rendez-vous ne peut plus être modifié.',
                style: context.text.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.x2),
              Text(
                'Seuls les rendez-vous en attente de confirmation peuvent être modifiés.',
                style: context.text.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.x6),
              AppButton(
                label: 'Retour aux détails',
                expand: false,
                onPressed: () => context.pop(),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpace.x10),
      children: [
        ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppSpace.x2),
              const AmbientLightBadge(),
              const SizedBox(height: AppSpace.x4),

              Text('Modification du rendez-vous', style: context.text.headlineLarge),
              const SizedBox(height: AppSpace.x2),
              Text(
                'Établissement : ${appt.hospitalName} (${appt.department})',
                style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: AppSpace.x6),

              // 1. Modifier la date
              SectionLabel('1. Nouvelle date'),
              AppCard(
                onTap: _pickDate,
                child: Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, color: c.action),
                    const SizedBox(width: AppSpace.x3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Date sélectionnée', style: context.text.bodySmall),
                          Text(
                            Formatters.date(_selectedDate!),
                            style: context.text.titleMedium,
                          ),
                        ],
                      ),
                    ),
                    AppButton(
                      label: 'Changer',
                      compact: true,
                      expand: false,
                      variant: AppButtonVariant.secondary,
                      onPressed: _pickDate,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.x6),

              // 2. Modifier le créneau horaire
              SectionLabel(
                '2. Créneau horaire',
                trailing: _validationErrors.containsKey('timeSlot')
                    ? Text(
                        _validationErrors['timeSlot']!,
                        style: context.text.labelSmall!.copyWith(color: c.danger),
                      )
                    : null,
              ),
              Consumer(
                builder: (context, ref, _) {
                  final slotsAsync = ref.watch(
                    timeSlotsFamilyProvider(
                      (
                        hospitalId: appt.hospitalId,
                        department: appt.department,
                        date: _selectedDate!,
                      ),
                    ),
                  );
                  return switch (slotsAsync) {
                    AsyncData(:final value) => TimeSlotPicker(
                        slots: value,
                        selectedSlot: _selectedTimeSlot,
                        onSlotSelected: (slot) {
                          setState(() {
                            _selectedTimeSlot = slot;
                            _validationErrors.remove('timeSlot');
                          });
                        },
                      ),
                    AsyncError() => Text(
                        'Erreur lors de la vérification des créneaux.',
                        style: context.text.bodyMedium!.copyWith(color: c.danger),
                      ),
                    _ => const LoadingView(label: 'Vérification des créneaux…'),
                  };
                },
              ),
              const SizedBox(height: AppSpace.x6),

              // 3. Modifier le motif
              SectionLabel('3. Motif de consultation'),
              TextField(
                controller: _reasonController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Précisez la raison de votre rendez-vous',
                  errorText: _validationErrors['reason'],
                ),
              ),
              const SizedBox(height: AppSpace.x6),

              // 4. Modifier les infos complémentaires
              SectionLabel('4. Informations complémentaires'),
              TextField(
                controller: _additionalInfoController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Précisions facultatives…',
                ),
              ),
              const SizedBox(height: AppSpace.x8),

              AppButton(
                label: 'Enregistrer les modifications',
                loading: formState.isLoading,
                onPressed: formState.isLoading ? null : _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
