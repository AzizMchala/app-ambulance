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
import '../../domain/entities/appointment_draft.dart';
import '../../domain/entities/hospital.dart';
import '../controllers/appointment_form_controller.dart';
import '../providers/appointment_providers.dart';
import '../providers/light_sensor_provider.dart';
import '../widgets/ambient_light_badge.dart';
import '../widgets/time_slot_picker.dart';

class AppointmentCreateScreen extends ConsumerStatefulWidget {
  const AppointmentCreateScreen({super.key});

  @override
  ConsumerState<AppointmentCreateScreen> createState() => _AppointmentCreateScreenState();
}

class _AppointmentCreateScreenState extends ConsumerState<AppointmentCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  Hospital? _selectedHospital;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  String? _selectedTimeSlot;
  final _reasonController = TextEditingController();
  final _additionalInfoController = TextEditingController();

  Map<String, String> _validationErrors = {};

  @override
  void dispose() {
    _reasonController.dispose();
    _additionalInfoController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(now) ? now : _selectedDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
      locale: const Locale('fr'),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _selectedTimeSlot = null; // Réinitialiser le créneau sur changement de date
        _validationErrors.remove('appointmentDate');
        _validationErrors.remove('timeSlot');
      });
    }
  }

  void _submit() {
    final l = AppLocalizations.of(context);
    setState(() => _validationErrors = {});

    final errors = <String, String>{};
    if (_selectedHospital == null) {
      errors['hospitalId'] = 'Veuillez sélectionner un hôpital.';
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
        title: const Text('Confirmer la demande ?'),
        content: Text(
          'Voulez-vous transmettre votre demande de rendez-vous à ${_selectedHospital!.name} pour le ${Formatters.date(_selectedDate)} à $_selectedTimeSlot ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (confirmed == true) {
        final draft = AppointmentDraft(
          hospitalId: _selectedHospital!.id,
          hospitalName: _selectedHospital!.name,
          department: _selectedHospital!.department,
          appointmentDate: _selectedDate,
          timeSlot: _selectedTimeSlot!,
          reason: _reasonController.text.trim(),
          additionalInfo: _additionalInfoController.text.trim().isEmpty
              ? null
              : _additionalInfoController.text.trim(),
        );

        try {
          await ref.read(appointmentFormControllerProvider.notifier).createAppointment(draft);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Votre demande de rendez-vous a été envoyée avec succès.'),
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
    final hospitalsAsync = ref.watch(hospitalsListProvider);
    final formState = ref.watch(appointmentFormControllerProvider);
    final lightState = ref.watch(lightSensorStateProvider).asData?.value;
    final isHighContrast = lightState?.isHighContrastRequired ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prendre un rendez-vous'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.x10),
            children: [
              ContentFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpace.x2),
                    const AmbientLightBadge(),
                    const SizedBox(height: AppSpace.x4),
                    Text(
                      'Nouvelle demande',
                      style: context.text.headlineLarge,
                    ),
                    const SizedBox(height: AppSpace.x2),
                    Text(
                      'Remplissez les informations ci-dessous pour effectuer votre demande auprès de l\'établissement de santé.',
                      style: context.text.bodyMedium,
                    ),
                    const SizedBox(height: AppSpace.x6),

                    // 1. Sélection de l'hôpital
                    SectionLabel(
                      '1. Établissement hospitalier',
                      trailing: _validationErrors.containsKey('hospitalId')
                          ? Text(
                              _validationErrors['hospitalId']!,
                              style: context.text.labelSmall!.copyWith(color: c.danger),
                            )
                          : null,
                    ),
                    switch (hospitalsAsync) {
                      AsyncData<List<Hospital>>(:final value) => DropdownButtonFormField<Hospital>(
                          initialValue: _selectedHospital,
                          isExpanded: true,
                          decoration: InputDecoration(
                            hintText: 'Choisir un hôpital',
                            prefixIcon: const Icon(Icons.local_hospital_outlined),
                            errorText: _validationErrors['hospitalId'],
                          ),
                          items: value.map((h) {
                            return DropdownMenuItem<Hospital>(
                              value: h,
                              child: Text(
                                '${h.name} (${h.department})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }).toList(),
                          onChanged: (hospital) {
                            setState(() {
                              _selectedHospital = hospital;
                              _selectedTimeSlot = null;
                              _validationErrors.remove('hospitalId');
                            });
                          },
                        ),
                      AsyncError() => InlineNotice(
                          tone: NoticeTone.danger,
                          message: 'Impossible de charger la liste des hôpitaux.',
                          action: AppButton(
                            label: l.commonRetry,
                            compact: true,
                            expand: false,
                            onPressed: () => ref.invalidate(hospitalsListProvider),
                          ),
                        ),
                      _ => const LoadingView(label: 'Chargement des établissements…'),
                    },
                    const SizedBox(height: AppSpace.x6),

                    // 2. Sélection de la date
                    SectionLabel('2. Date du rendez-vous'),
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
                                  Formatters.date(_selectedDate),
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
                    if (_validationErrors.containsKey('appointmentDate')) ...[
                      const SizedBox(height: AppSpace.x1),
                      Text(
                        _validationErrors['appointmentDate']!,
                        style: context.text.bodySmall!.copyWith(color: c.danger),
                      ),
                    ],
                    const SizedBox(height: AppSpace.x6),

                    // 3. Sélection du créneau horaire
                    SectionLabel(
                      '3. Créneau horaire disponible',
                      trailing: _validationErrors.containsKey('timeSlot')
                          ? Text(
                              _validationErrors['timeSlot']!,
                              style: context.text.labelSmall!.copyWith(color: c.danger),
                            )
                          : null,
                    ),
                    if (_selectedHospital == null)
                      Text(
                        'Veuillez d\'abord sélectionner un hôpital.',
                        style: context.text.bodyMedium!.copyWith(color: c.inkMuted),
                      )
                    else
                      Consumer(
                        builder: (context, ref, _) {
                          final slotsAsync = ref.watch(
                            timeSlotsFamilyProvider(
                              (
                                hospitalId: _selectedHospital!.id,
                                department: _selectedHospital!.department,
                                date: _selectedDate,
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
                                'Erreur de chargement des créneaux.',
                                style: context.text.bodyMedium!.copyWith(color: c.danger),
                              ),
                            _ => const LoadingView(label: 'Vérification des créneaux…'),
                          };
                        },
                      ),
                    const SizedBox(height: AppSpace.x6),

                    // 4. Motif du rendez-vous
                    SectionLabel('4. Motif de la consultation'),
                    TextField(
                      controller: _reasonController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: 'Ex. Consultation de suivi, douleurs abdominales, bilan annuel…',
                        errorText: _validationErrors['reason'],
                      ),
                      onChanged: (_) {
                        if (_validationErrors.containsKey('reason')) {
                          setState(() => _validationErrors.remove('reason'));
                        }
                      },
                    ),
                    const SizedBox(height: AppSpace.x6),

                    // 5. Informations complémentaires
                    SectionLabel('5. Informations complémentaires (Facultatif)'),
                    TextField(
                      controller: _additionalInfoController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Précisions, traitements actuels, antécédents pertinents…',
                      ),
                    ),
                    const SizedBox(height: AppSpace.x8),

                    // Message d'erreur global si présent dans formState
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
                      label: 'Envoyer la demande',
                      loading: formState.isLoading,
                      variant: isHighContrast ? AppButtonVariant.primary : AppButtonVariant.primary,
                      onPressed: formState.isLoading ? null : _submit,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
