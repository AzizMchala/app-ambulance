import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/hospital.dart';
import '../providers/appointment_providers.dart';

/// Horaires de réception d'un établissement et fermetures ponctuelles.
class HospitalScheduleManagementScreen extends ConsumerStatefulWidget {
  const HospitalScheduleManagementScreen({super.key, this.hospitalId});

  final int? hospitalId;

  @override
  ConsumerState<HospitalScheduleManagementScreen> createState() => _HospitalScheduleManagementScreenState();
}

class _HospitalScheduleManagementScreenState extends ConsumerState<HospitalScheduleManagementScreen> {
  static const _days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  static const _durations = [15, 20, 30, 45, 60];

  late int? _hospitalId = widget.hospitalId;
  int? _loadedId;
  String _start = '08:00';
  String _end = '17:00';
  int _duration = 30;
  Set<int> _openDays = {};

  DateTime _closedDate = DateTime.now().add(const Duration(days: 1));
  String? _closedSlot;
  final _reason = TextEditingController();
  bool _saving = false;
  bool _blocking = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _load(Hospital h) {
    _loadedId = h.id;
    _start = h.workingHoursStart;
    _end = h.workingHoursEnd;
    _duration = h.slotDurationMinutes;
    _openDays = h.availableDays.toSet();
    _closedSlot = null;
  }

  static int _minutes(String time) => int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3, 5));

  static String _time(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  List<String> get _slots => [
    for (var t = _minutes(_start); t + _duration <= _minutes(_end); t += _duration)
      '${_time(t)} - ${_time(t + _duration)}',
  ];

  Future<String?> _pickTime(String current) async {
    final m = _minutes(current);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    return picked == null ? null : _time(picked.hour * 60 + picked.minute);
  }

  Future<void> _run(Future<void> Function() action, String success, ValueChanged<bool> busy) async {
    setState(() => busy(true));
    try {
      await action();
      if (mounted) AppFeedback.toast(context, success);
    } on AppFailure catch (f) {
      if (mounted) AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), f), error: true);
    } finally {
      if (mounted) setState(() => busy(false));
    }
  }

  void _save(int hospitalId) {
    if (_openDays.isEmpty) {
      AppFeedback.toast(context, 'Choisissez au moins un jour d’ouverture.', error: true);
      return;
    }
    if (_minutes(_end) <= _minutes(_start)) {
      AppFeedback.toast(context, 'La fermeture doit suivre l’ouverture.', error: true);
      return;
    }
    _run(() async {
      await ref
          .read(appointmentRepositoryProvider)
          .updateHospitalSchedule(
            hospitalId: hospitalId,
            workingHoursStart: _start,
            workingHoursEnd: _end,
            slotDurationMinutes: _duration,
            availableDays: (_openDays.toList()..sort()).join(','),
          );
      ref.invalidate(hospitalsListProvider);
    }, 'Horaires enregistrés.', (v) => _saving = v);
  }

  void _close(int hospitalId) => _run(() async {
    await ref
        .read(appointmentRepositoryProvider)
        .blockSlot(
          hospitalId: hospitalId,
          blockedDate: _closedDate,
          timeSlot: _closedSlot,
          reason: _reason.text.trim().isEmpty ? null : _reason.text.trim(),
        );
    _reason.clear();
  }, 'Fermeture enregistrée. Les patients ne peuvent plus réserver ce créneau.', (v) => _blocking = v);

  @override
  Widget build(BuildContext context) {
    final hospitals = ref.watch(hospitalsListProvider);
    final error = hospitals.error;
    return Scaffold(
      appBar: AppBar(title: const Text('Horaires')),
      body: switch (hospitals.value) {
        null when error != null => ErrorView(
          message: failureMessage(AppLocalizations.of(context), error is AppFailure ? error : UnexpectedFailure(error)),
          onRetry: () => ref.invalidate(hospitalsListProvider),
        ),
        null => const LoadingView(),
        [] => const MessageView(
          icon: Icons.local_hospital_outlined,
          title: 'Aucun établissement',
          body: 'Aucun hôpital actif n’est enregistré.',
        ),
        final list => _form(list),
      },
    );
  }

  Widget _form(List<Hospital> hospitals) {
    final selected = hospitals.firstWhere((h) => h.id == _hospitalId, orElse: () => hospitals.first);
    if (_loadedId != selected.id) _load(selected);

    Widget time(String label, String value, ValueChanged<String> onPicked) => InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () async {
        final picked = await _pickTime(value);
        if (picked != null && mounted) {
          setState(() {
            onPicked(picked);
            _closedSlot = null;
          });
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.schedule_rounded)),
        child: Text(value),
      ),
    );

    const gap = SizedBox(height: AppSpace.x4);
    return ListView(
      padding: const EdgeInsets.only(top: AppSpace.x3, bottom: AppSpace.x10),
      children: [
        ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<int>(
                initialValue: selected.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Établissement'),
                items: [for (final h in hospitals) DropdownMenuItem(value: h.id, child: Text(h.name))],
                onChanged: (id) => setState(() => _hospitalId = id),
              ),
              const SizedBox(height: AppSpace.x6),
              const SectionLabel('Réception'),
              Wrap(
                spacing: AppSpace.x2,
                runSpacing: AppSpace.x2,
                children: [
                  for (final (i, day) in _days.indexed)
                    FilterChip(
                      label: Text(day),
                      selected: _openDays.contains(i + 1),
                      showCheckmark: false,
                      onSelected: (on) => setState(() => on ? _openDays.add(i + 1) : _openDays.remove(i + 1)),
                    ),
                ],
              ),
              gap,
              Row(
                children: [
                  Expanded(child: time('Ouverture', _start, (v) => _start = v)),
                  const SizedBox(width: AppSpace.x3),
                  Expanded(child: time('Fermeture', _end, (v) => _end = v)),
                ],
              ),
              gap,
              DropdownButtonFormField<int>(
                key: ValueKey('duration-${selected.id}'),
                initialValue: _duration,
                decoration: const InputDecoration(labelText: 'Durée d’un rendez-vous'),
                items: [
                  for (final d in {..._durations, _duration}.toList()..sort())
                    DropdownMenuItem(value: d, child: Text('$d min')),
                ],
                onChanged: (d) => setState(() {
                  _duration = d!;
                  _closedSlot = null;
                }),
              ),
              gap,
              AppButton(label: 'Enregistrer les horaires', loading: _saving, onPressed: () => _save(selected.id)),
              const SizedBox(height: AppSpace.x8),
              const SectionLabel('Fermeture ponctuelle'),
              InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _closedDate,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null && mounted) setState(() => _closedDate = picked);
                },
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date', suffixIcon: Icon(Icons.event_rounded)),
                  child: Text(Formatters.date(_closedDate)),
                ),
              ),
              gap,
              DropdownButtonFormField<String?>(
                key: ValueKey('slot-${selected.id}-$_start-$_end-$_duration'),
                initialValue: _closedSlot,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Créneau'),
                items: [
                  const DropdownMenuItem(child: Text('Toute la journée')),
                  for (final s in _slots) DropdownMenuItem(value: s, child: Text(s)),
                ],
                onChanged: (s) => setState(() => _closedSlot = s),
              ),
              gap,
              TextField(
                controller: _reason,
                maxLength: 255,
                decoration: const InputDecoration(labelText: 'Motif (facultatif)'),
              ),
              const SizedBox(height: AppSpace.x2),
              AppButton(
                label: 'Fermer ce créneau',
                variant: AppButtonVariant.secondary,
                loading: _blocking,
                onPressed: () => _close(selected.id),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
