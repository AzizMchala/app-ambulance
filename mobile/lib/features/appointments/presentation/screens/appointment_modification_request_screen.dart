import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../domain/entities/appointment.dart';
import '../../domain/entities/appointment_draft.dart';
import '../appointments_paths.dart';
import '../controllers/appointment_detail_controller.dart';
import '../controllers/modification_form_controller.dart';
import '../providers/appointment_providers.dart';
import '../widgets/ambient_light_badge.dart';
import '../widgets/time_slot_picker.dart';

class AppointmentModificationRequestScreen extends ConsumerStatefulWidget {
  const AppointmentModificationRequestScreen({super.key, required this.appointmentId});

  final int appointmentId;

  @override
  ConsumerState<AppointmentModificationRequestScreen> createState() =>
      _AppointmentModificationRequestScreenState();
}

class _AppointmentModificationRequestScreenState
    extends ConsumerState<AppointmentModificationRequestScreen> {
  Appointment? _appointment;
  DateTime? _selectedDate;
  String? _selectedTimeSlot;
  late final TextEditingController _reasonController;
  late final TextEditingController _messageController;
  Map<String, String> _validationErrors = {};
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController();
    _messageController = TextEditingController();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  void _initFromAppointment(Appointment appt) {
    if (_initialized) return;
    _appointment = appt;
    _selectedDate = appt.appointmentDate;
    _selectedTimeSlot = appt.timeSlot;
    _reasonController.text = appt.reason;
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
      errors['reason'] = 'Veuillez préciser le motif.';
    } else if (reason.length < 5) {
      errors['reason'] = 'Le motif doit contenir au moins 5 caractères.';
    }

    if (errors.isNotEmpty) {
      setState(() => _validationErrors = errors);
      return;
    }

    final oldDateStr = Formatters.date(_appointment!.appointmentDate);
    final newDateStr = Formatters.date(_selectedDate!);

    showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Soumettre la demande de modification ?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Résumé du changement demandé :',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text('• Date : $oldDateStr ➔ $newDateStr'),
            Text('• Créneau : ${_appointment!.timeSlot} ➔ $_selectedTimeSlot'),
            Text('• Motif : $reason'),
            const SizedBox(height: 12),
            const Text(
              'Remarque : Le rendez-vous d\'origine reste valide tant que l\'hôpital n\'a pas validé cette demande.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Soumettre la demande'),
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
        );

        try {
          await ref
              .read(modificationFormControllerProvider.notifier)
              .createModificationRequest(
                appointmentId: widget.appointmentId,
                draft: draft,
                patientMessage: _messageController.text.trim().isEmpty
                    ? null
                    : _messageController.text.trim(),
              );

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Demande de modification soumise avec succès. L\'approbation de l\'hôpital est requise.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
            context.pushReplacement(AppointmentsPaths.myModifications);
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
    final formState = ref.watch(modificationFormControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text('Demander une modification #${widget.appointmentId}'),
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
    AsyncValue<dynamic> formState,
  ) {
    final l = AppLocalizations.of(context);
    _initFromAppointment(appt);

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

              Text('Demande de modification', style: context.text.headlineLarge),
              const SizedBox(height: AppSpace.x2),
              InlineNotice(
                tone: NoticeTone.warning,
                message:
                    'Cette demande sera envoyée à ${appt.hospitalName}. Votre rendez-vous d\'origine reste inchangé en attendant la décision de l\'hôpital.',
              ),
              const SizedBox(height: AppSpace.x6),

              // 1. Nouvelle date
              SectionLabel('1. Date souhaitée'),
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
                          Text('Nouvelle date', style: context.text.bodySmall),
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

              // 2. Créneau horaire
              SectionLabel(
                '2. Créneau horaire souhaité',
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
                        'Erreur lors du chargement des créneaux.',
                        style: context.text.bodyMedium!.copyWith(color: c.danger),
                      ),
                    _ => const LoadingView(label: 'Vérification des créneaux…'),
                  };
                },
              ),
              const SizedBox(height: AppSpace.x6),

              // 3. Motif
              SectionLabel('3. Motif de consultation'),
              TextField(
                controller: _reasonController,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Motif de consultation',
                  errorText: _validationErrors['reason'],
                ),
              ),
              const SizedBox(height: AppSpace.x6),

              // 4. Message d'explication pour l'hôpital
              SectionLabel('4. Message explicatif pour l\'hôpital (Facultatif)'),
              TextField(
                controller: _messageController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Ex. "Contrainte professionnelle imprévue", "Déplacement impossible"...',
                ),
              ),
              const SizedBox(height: AppSpace.x8),

              if (formState is AsyncError) ...[
                InlineNotice(
                  tone: NoticeTone.danger,
                  message: failureMessage(
                    l,
                    formState.error is AppFailure
                        ? formState.error as AppFailure
                        : UnexpectedFailure(formState.error),
                  ),
                ),
                const SizedBox(height: AppSpace.x4),
              ],

              AppButton(
                label: 'Soumettre la demande de modification',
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
