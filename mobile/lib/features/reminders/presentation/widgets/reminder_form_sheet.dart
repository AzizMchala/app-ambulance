import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/medication_reminder.dart';
import '../controllers/reminders_controller.dart';
import 'reminder_format.dart';

/// Feuille modale d'ajout ou de modification d'un rappel.
class ReminderFormSheet extends ConsumerStatefulWidget {
  const ReminderFormSheet({super.key, this.existing});

  final MedicationReminder? existing;

  static Future<bool> show(BuildContext context, {MedicationReminder? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ReminderFormSheet(existing: existing),
    );
    return saved ?? false;
  }

  @override
  ConsumerState<ReminderFormSheet> createState() => _ReminderFormSheetState();
}

class _ReminderFormSheetState extends ConsumerState<ReminderFormSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _dosage;
  late final TextEditingController _instructions;
  late TimeOfDay _time;
  late ReminderFrequency _frequency;
  late final Set<int> _days;
  late bool _gesture;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _name = TextEditingController(text: r?.medicationName ?? '');
    _dosage = TextEditingController(text: r?.dosage ?? '');
    _instructions = TextEditingController(text: r?.instructions ?? '');
    _time = r == null ? const TimeOfDay(hour: 8, minute: 0) : TimeOfDay(hour: r.hour, minute: r.minute);
    _frequency = r?.frequency ?? ReminderFrequency.daily;
    _days = {...?r?.daysOfWeek};
    _gesture = r?.snoozeGestureEnabled ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _instructions.dispose();
    super.dispose();
  }

  String get _timeText =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Heure de prise',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    if (_frequency == ReminderFrequency.weekly && _days.isEmpty) {
      setState(() => _error = 'Choisissez au moins un jour de la semaine.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final input = MedicationReminderInput(
      medicationName: _name.text,
      dosage: _dosage.text,
      scheduleTime: _timeText,
      frequency: _frequency,
      daysOfWeek: _days.toList()..sort(),
      instructions: _instructions.text,
      isActive: widget.existing?.isActive ?? true,
      snoozeGestureEnabled: _gesture,
    );
    final controller = ref.read(remindersControllerProvider.notifier);
    try {
      final existing = widget.existing;
      if (existing == null) {
        await controller.create(input);
      } else {
        await controller.edit(existing.id, input);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ValidationFailure catch (f) {
      if (mounted) setState(() => _error = f.fields.values.join('\n'));
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final isEdit = widget.existing != null;

    ChoiceChip chip({required String label, required bool selected, required VoidCallback onTap}) => ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: _busy ? null : (_) => setState(onTap),
      showCheckmark: false,
      backgroundColor: c.surfaceSunken,
      selectedColor: c.action,
      side: BorderSide(color: selected ? c.action : c.line),
      labelStyle: context.text.labelMedium!.copyWith(
        color: selected ? c.onAction : c.ink,
        fontWeight: FontWeight.w600,
      ),
    );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.x2, AppSpace.gutter, AppSpace.x6),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isEdit ? 'Modifier le rappel' : 'Nouveau rappel', style: context.text.headlineMedium),
              const SizedBox(height: AppSpace.x1),
              Text(
                'Une heure par rappel. Pour matin et soir, créez deux rappels.',
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: AppSpace.x6),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Nom du médicament',
                  prefixIcon: Icon(Icons.medication_outlined),
                  counterText: '',
                ),
                validator: (v) => (v ?? '').trim().length < 2 ? '2 caractères minimum.' : null,
              ),
              const SizedBox(height: AppSpace.x4),
              TextFormField(
                controller: _dosage,
                textInputAction: TextInputAction.next,
                maxLength: 60,
                decoration: const InputDecoration(
                  labelText: 'Dosage (ex. 500 mg)',
                  prefixIcon: Icon(Icons.scale_outlined),
                  counterText: '',
                ),
                validator: (v) => (v ?? '').trim().isEmpty ? l.authFieldRequired : null,
              ),
              const SizedBox(height: AppSpace.x4),
              AppCard(
                color: c.surfaceSunken,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4, vertical: AppSpace.x3),
                onTap: _busy ? null : _pickTime,
                child: Row(
                  children: [
                    Icon(Icons.schedule_rounded, color: c.action),
                    const SizedBox(width: AppSpace.x3),
                    Expanded(child: Text('Heure de prise', style: context.text.titleSmall)),
                    Text(_timeText, style: context.text.headlineSmall!.copyWith(color: c.action)),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.x5),
              Text('Fréquence', style: context.text.titleSmall),
              const SizedBox(height: AppSpace.x2),
              Wrap(
                spacing: AppSpace.x2,
                runSpacing: AppSpace.x1,
                children: [
                  chip(
                    label: 'Tous les jours',
                    selected: _frequency == ReminderFrequency.daily,
                    onTap: () => _frequency = ReminderFrequency.daily,
                  ),
                  chip(
                    label: 'Certains jours',
                    selected: _frequency == ReminderFrequency.weekly,
                    onTap: () => _frequency = ReminderFrequency.weekly,
                  ),
                ],
              ),
              if (_frequency == ReminderFrequency.weekly) ...[
                const SizedBox(height: AppSpace.x2),
                Wrap(
                  spacing: AppSpace.x2,
                  runSpacing: AppSpace.x1,
                  children: [
                    for (var day = 1; day <= 7; day++)
                      chip(
                        label: weekdayShortNames[day - 1],
                        selected: _days.contains(day),
                        onTap: () => _days.contains(day) ? _days.remove(day) : _days.add(day),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpace.x5),
              TextFormField(
                controller: _instructions,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 300,
                maxLines: null,
                decoration: const InputDecoration(
                  labelText: 'Consignes (ex. Pendant le repas)',
                  prefixIcon: Icon(Icons.notes_rounded),
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpace.x4),
              AppCard(
                color: c.surfaceSunken,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4, vertical: AppSpace.x2),
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Retourner pour reporter', style: context.text.titleSmall),
                  subtitle: Text(
                    'Application ouverte, posez le téléphone face vers le bas 1 seconde pour reporter de 10 min. '
                    'Ce geste ne confirme jamais une prise.',
                    style: context.text.bodySmall,
                  ),
                  value: _gesture,
                  onChanged: _busy ? null : (v) => setState(() => _gesture = v),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpace.x4),
                InlineNotice(tone: NoticeTone.danger, message: _error!),
              ],
              const SizedBox(height: AppSpace.x6),
              AppButton(label: l.commonSave, loading: _busy, onPressed: _submit),
              const SizedBox(height: AppSpace.x2),
              AppButton(
                label: l.commonCancel,
                variant: AppButtonVariant.secondary,
                onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
