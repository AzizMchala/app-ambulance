import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/medication_reminder.dart';
import '../controllers/reminders_controller.dart';
import 'reminder_format.dart';
import 'treatment_days_field.dart';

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
  late final TextEditingController _treatmentDays;
  late TimeOfDay _time;
  late ReminderFrequency _frequency;
  late final Set<int> _days;
  late bool _gesture;
  late bool _limited;

  /// Choisie par le patient. Sinon : aujourd'hui, ou demain si l'heure de prise est passée.
  DateTime? _pickedStart;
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
    _limited = r?.isLimited ?? false;
    _pickedStart = r?.startDate;
    _treatmentDays = TextEditingController(text: _limited ? '${r!.totalDays}' : '7');
  }

  @override
  void dispose() {
    _name.dispose();
    _dosage.dispose();
    _instructions.dispose();
    _treatmentDays.dispose();
    super.dispose();
  }

  String get _timeText =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  DateTime get _start {
    final now = DateTime.now();
    final passed = !DateTime(now.year, now.month, now.day, _time.hour, _time.minute).isAfter(now);
    return _pickedStart ?? addDays(now, passed ? 1 : 0);
  }

  DateTime? get _end {
    final days = TreatmentDaysField.parse(_treatmentDays.text);
    return days == null ? null : addDays(_start, days - 1);
  }

  int _dosesLeft(DateTime end) => MedicationReminder(
    id: '',
    medicationName: '',
    dosage: '',
    scheduleTime: _timeText,
    frequency: _frequency,
    daysOfWeek: _days.toList(),
    startDate: dayOnly(_start),
    endDate: end,
    createdAt: DateTime.now(),
  ).dosesFrom(DateTime.now()).length;

  Future<void> _pickStart() async {
    final today = dayOnly(DateTime.now());
    final current = dayOnly(_start);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: current.isBefore(today) ? current : today,
      lastDate: addDays(today, maxTreatmentDays),
      helpText: 'Premier jour du traitement',
    );
    if (picked != null && mounted) setState(() => _pickedStart = picked);
  }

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
    final end = _limited ? _end : null;
    if (end != null && widget.existing == null && _dosesLeft(end) == 0) {
      setState(() => _error = 'Aucune prise ne tombe pendant ce traitement. Changez la durée, la date ou les jours.');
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
      startDate: _limited ? _start : null,
      endDate: end,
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
    final end = _end;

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
              Text('Durée du traitement', style: context.text.titleSmall),
              const SizedBox(height: AppSpace.x2),
              Wrap(
                spacing: AppSpace.x2,
                runSpacing: AppSpace.x1,
                children: [
                  chip(label: 'Continu', selected: !_limited, onTap: () => _limited = false),
                  chip(label: 'Durée limitée', selected: _limited, onTap: () => _limited = true),
                ],
              ),
              if (_limited) ...[
                const SizedBox(height: AppSpace.x3),
                AppCard(
                  color: c.surfaceSunken,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4, vertical: AppSpace.x3),
                  onTap: _busy ? null : _pickStart,
                  child: Row(
                    children: [
                      Icon(Icons.today_rounded, color: c.action),
                      const SizedBox(width: AppSpace.x3),
                      Expanded(child: Text('Premier jour', style: context.text.titleSmall)),
                      Text(Formatters.date(_start), style: context.text.titleSmall!.copyWith(color: c.action)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.x3),
                TreatmentDaysField(
                  controller: _treatmentDays,
                  label: 'Nombre de jours',
                  shortcuts: const [3, 5, 7, 10, 14, 30],
                  enabled: !_busy,
                  onChanged: () => setState(() {}),
                ),
                if (end != null) ...[
                  const SizedBox(height: AppSpace.x2),
                  Text(
                    'Dernier jour : ${Formatters.date(end)} • prises à venir : ${_dosesLeft(end)}',
                    style: context.text.bodySmall,
                  ),
                ],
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
