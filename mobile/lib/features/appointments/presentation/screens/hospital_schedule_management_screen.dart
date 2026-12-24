import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/presentation/account_menu.dart';
import '../providers/appointment_providers.dart';

class HospitalScheduleManagementScreen extends ConsumerStatefulWidget {
  const HospitalScheduleManagementScreen({super.key, this.hospitalId});

  final int? hospitalId;

  @override
  ConsumerState<HospitalScheduleManagementScreen> createState() =>
      _HospitalScheduleManagementScreenState();
}

class _HospitalScheduleManagementScreenState
    extends ConsumerState<HospitalScheduleManagementScreen> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _startCtrl;
  late TextEditingController _endCtrl;
  late TextEditingController _durationCtrl;

  DateTime _blockedDate = DateTime.now().add(const Duration(days: 1));
  final _reasonCtrl = TextEditingController();
  final _blockedSlotCtrl = TextEditingController();

  bool _isSaving = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _startCtrl = TextEditingController(text: '08:00');
    _endCtrl = TextEditingController(text: '17:00');
    _durationCtrl = TextEditingController(text: '30');
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    _durationCtrl.dispose();
    _reasonCtrl.dispose();
    _blockedSlotCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveSchedule() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _statusMsg = null;
    });

    try {
      final repo = ref.read(appointmentRepositoryProvider);
      final hId = widget.hospitalId ?? 1;

      await repo.updateHospitalSchedule(
        hospitalId: hId,
        workingHoursStart: _startCtrl.text.trim(),
        workingHoursEnd: _endCtrl.text.trim(),
        slotDurationMinutes: int.parse(_durationCtrl.text.trim()),
        availableDays: '1,2,3,4,5',
      );

      setState(() {
        _statusMsg = 'Configuration horaire enregistrée avec succès !';
      });
    } catch (e) {
      setState(() {
        _statusMsg = 'Erreur lors de la sauvegarde du planning.';
      });
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  Future<void> _blockSlot() async {
    setState(() {
      _isSaving = true;
      _statusMsg = null;
    });

    try {
      final repo = ref.read(appointmentRepositoryProvider);
      final hId = widget.hospitalId ?? 1;

      await repo.blockSlot(
        hospitalId: hId,
        blockedDate: _blockedDate,
        timeSlot: _blockedSlotCtrl.text.trim().isNotEmpty ? _blockedSlotCtrl.text.trim() : null,
        reason: _reasonCtrl.text.trim().isNotEmpty ? _reasonCtrl.text.trim() : null,
      );

      _reasonCtrl.clear();
      _blockedSlotCtrl.clear();

      setState(() {
        _statusMsg = 'Créneau ou date bloqué(e) avec succès !';
      });
    } catch (e) {
      setState(() {
        _statusMsg = 'Erreur lors du blocage du créneau.';
      });
    } finally {
      setState(() {
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestion des créneaux hospitaliers'),
        actions: const [
          AccountMenuButton(),
          SizedBox(width: AppSpace.x2),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: AppSpace.x10),
          child: ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpace.x2),
                Text(
                  'Configuration du planning',
                  style: context.text.headlineLarge,
                ),
                const SizedBox(height: AppSpace.x1),
                Text(
                  'Définissez les heures d\'ouverture, la durée des rendez-vous et bloquez des dates spécifiques.',
                  style: context.text.bodyMedium,
                ),
                const SizedBox(height: AppSpace.x6),

                if (_statusMsg != null) ...[
                  AppCard(
                    color: c.actionTint,
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded, color: c.action),
                        const SizedBox(width: AppSpace.x3),
                        Expanded(child: Text(_statusMsg!, style: context.text.bodyMedium)),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.x6),
                ],

                Form(
                  key: _formKey,
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Heures de réception', style: context.text.titleMedium),
                        const SizedBox(height: AppSpace.x4),

                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _startCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Heure de début',
                                  hintText: '08:00',
                                ),
                                validator: (v) => (v == null || v.isBlank) ? 'Requis' : null,
                              ),
                            ),
                            const SizedBox(width: AppSpace.x3),
                            Expanded(
                              child: TextFormField(
                                controller: _endCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Heure de fin',
                                  hintText: '17:00',
                                ),
                                validator: (v) => (v == null || v.isBlank) ? 'Requis' : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.x4),

                        TextFormField(
                          controller: _durationCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Durée par rendez-vous (minutes)',
                            hintText: '30',
                          ),
                          validator: (v) => (v == null || int.tryParse(v) == null) ? 'Entrez un nombre valide' : null,
                        ),
                        const SizedBox(height: AppSpace.x4),

                        AppButton(
                          label: 'Enregistrer la configuration',
                          loading: _isSaving,
                          onPressed: _saveSchedule,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: AppSpace.x6),

                // Section Blocage de créneau / date
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bloquer une date ou un créneau', style: context.text.titleMedium),
                      const SizedBox(height: AppSpace.x2),
                      Text(
                        'Indiquez une date ou un créneau précis à fermer pour congés, travaux ou indisponibilité.',
                        style: context.text.bodySmall,
                      ),
                      const SizedBox(height: AppSpace.x4),

                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.calendar_today_rounded, size: 18),
                              label: Text(Formatters.date(_blockedDate)),
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _blockedDate,
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now().add(const Duration(days: 365)),
                                );
                                if (picked != null) {
                                  setState(() => _blockedDate = picked);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.x3),

                      TextFormField(
                        controller: _blockedSlotCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Créneau spécifique (optionnel)',
                          hintText: 'ex: 09:00 - 09:30 (laisser vide pour toute la journée)',
                        ),
                      ),
                      const SizedBox(height: AppSpace.x3),

                      TextFormField(
                        controller: _reasonCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Motif du blocage',
                          hintText: 'ex: Travaux, Jour férié, Réunion de service...',
                        ),
                      ),
                      const SizedBox(height: AppSpace.x4),

                      AppButton(
                        label: 'Bloquer ce créneau',
                        variant: AppButtonVariant.secondary,
                        loading: _isSaving,
                        onPressed: _blockSlot,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

extension on String? {
  bool get isBlank => this == null || this!.trim().isEmpty;
}
