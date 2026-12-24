import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/accelerometer_snooze_service.dart';
import '../../domain/medication_reminder.dart';
import '../controllers/reminders_controller.dart';
import 'extend_treatment_sheet.dart';
import 'reminder_card.dart';
import 'reminder_form_sheet.dart';
import 'reminder_format.dart';
import 'reminder_history_sheet.dart';

/// Onglet « Rappels » du module E5.
class MedicationRemindersTab extends ConsumerStatefulWidget {
  const MedicationRemindersTab({super.key});

  @override
  ConsumerState<MedicationRemindersTab> createState() => _MedicationRemindersTabState();
}

class _MedicationRemindersTabState extends ConsumerState<MedicationRemindersTab> {
  late final AppLifecycleListener _lifecycle;
  final Set<String> _busyIds = {};
  bool _foreground = true;

  RemindersController get _controller => ref.read(remindersControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => setState(() => _foreground = false),
      onShow: () {
        setState(() => _foreground = true);
        ref.read(reminderClockProvider.notifier).tick();
        _reload(silent: true);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _showFailure(AppFailure failure) {
    if (mounted) AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), failure), error: true);
  }

  Future<void> _reload({bool silent = false}) async {
    try {
      await _controller.reload();
    } on AppFailure catch (f) {
      if (!silent) _showFailure(f);
    }
  }

  /// Lance une action sur un rappel en bloquant ses boutons pour éviter un double envoi.
  Future<void> _run(String id, Future<void> Function() action, {required String done}) async {
    if (!_busyIds.add(id)) return;
    setState(() {});
    try {
      await action();
      if (mounted) {
        ref.read(reminderClockProvider.notifier).tick();
        AppFeedback.toast(context, done);
      }
    } on AppFailure catch (f) {
      _showFailure(f);
    } finally {
      _busyIds.remove(id);
      if (mounted) setState(() {});
    }
  }

  Future<void> _confirm(MedicationReminder r) async {
    final now = DateTime.now();
    final next = r.nextOccurrence(now);
    if (r.statusAt(now) == DoseStatus.upcoming && next != null) {
      final tooEarly = next.difference(now) > MedicationReminder.earlyWindow;
      final confirmed = await AppFeedback.confirm(
        context,
        title: 'Confirmer maintenant ?',
        body:
            'La prise de ${r.medicationName} est prévue ${dayAndTime(next, now)}.'
            '${tooEarly ? ' Ce rappel sonnera quand même.' : ''}',
        confirmLabel: 'Oui, je l\'ai pris',
        cancelLabel: AppLocalizations.of(context).commonCancel,
      );
      if (!confirmed) return;
    }
    await _run(r.id, () => _controller.confirmIntake(r.id), done: 'Prise confirmée.');
  }

  Future<void> _snooze(MedicationReminder r) =>
      _run(r.id, () => _controller.snooze(r.id), done: '${r.medicationName} reporté de 10 minutes.');

  Future<void> _extend(MedicationReminder r) async {
    final newEnd = await ExtendTreatmentSheet.show(context, r);
    if (newEnd == null) return;
    await _run(
      r.id,
      () => _controller.edit(r.id, r.toInput(isActive: true, endDate: newEnd)),
      done: 'Traitement prolongé jusqu\'au ${Formatters.date(newEnd)}.',
    );
  }

  Future<void> _onMenu(MedicationReminder r, ReminderMenuAction action) async {
    switch (action) {
      case ReminderMenuAction.edit:
        await ReminderFormSheet.show(context, existing: r);
      case ReminderMenuAction.extend:
        await _extend(r);
      case ReminderMenuAction.history:
        await ReminderHistorySheet.show(context, r);
      case ReminderMenuAction.delete:
        final l = AppLocalizations.of(context);
        final confirmed = await AppFeedback.confirm(
          context,
          title: 'Supprimer ce rappel ?',
          body: 'Le rappel de ${r.medicationName} et son historique de prises seront supprimés.',
          confirmLabel: l.commonDelete,
          cancelLabel: l.commonCancel,
          danger: true,
        );
        if (confirmed) await _run(r.id, () => _controller.delete(r.id), done: 'Rappel supprimé.');
    }
  }

  void _onFaceDown(List<MedicationReminder> targets) {
    NajdHaptics.heartbeat();
    for (final r in targets) {
      _snooze(r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(reminderClockProvider);
    final reminders = ref.watch(remindersControllerProvider);

    final gestureTargets = [
      for (final r in reminders.value ?? const <MedicationReminder>[])
        if (r.snoozeGestureEnabled && r.statusAt(now) == DoseStatus.due) r,
    ];
    // Le capteur n'est lu que si l'écran est visible et qu'une prise est attendue.
    if (_foreground && gestureTargets.isNotEmpty) {
      ref.listen(faceDownGestureProvider, (_, next) {
        if (next.hasValue) _onFaceDown(gestureTargets);
      });
    }

    return reminders.when(
      loading: () => const LoadingView(label: 'Chargement de vos rappels…'),
      error: (error, _) => ErrorView(
        message: failureMessage(l, error is AppFailure ? error : UnexpectedFailure(error)),
        onRetry: () => ref.invalidate(remindersControllerProvider),
      ),
      data: (list) => RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: AppSpace.x4),
          children: [
            ContentFrame(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(reminders: list, now: now),
                  const _NotificationNotice(),
                  const SizedBox(height: AppSpace.x5),
                  if (list.isEmpty)
                    const MessageView(
                      icon: Icons.medication_outlined,
                      title: 'Aucun rappel',
                      body: 'Ajoutez un médicament et son heure de prise.',
                    ),
                  for (final r in _sorted(list, now))
                    Padding(
                      key: ValueKey(r.id),
                      padding: const EdgeInsets.only(bottom: AppSpace.x3),
                      child: ReminderCard(
                        reminder: r,
                        now: now,
                        busy: _busyIds.contains(r.id),
                        onConfirm: () => _confirm(r),
                        onSnooze: () => _snooze(r),
                        onExtend: () => _extend(r),
                        onActiveChanged: (active) => _run(
                          r.id,
                          () => _controller.setActive(r, active),
                          done: active ? 'Rappel activé.' : 'Rappel mis en pause.',
                        ),
                        onMenu: (action) => _onMenu(r, action),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Prises attendues d'abord, puis reportées, à venir, prises, en pause et terminées.
  static List<MedicationReminder> _sorted(List<MedicationReminder> list, DateTime now) =>
      [...list]..sort((a, b) {
        final byStatus = a.statusAt(now).index.compareTo(b.statusAt(now).index);
        return byStatus != 0 ? byStatus : a.scheduleTime.compareTo(b.scheduleTime);
      });
}

class _Header extends StatelessWidget {
  const _Header({required this.reminders, required this.now});

  final List<MedicationReminder> reminders;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final due = reminders.where((r) => r.statusAt(now) == DoseStatus.due).length;
    final summary = switch (due) {
      0 => 'Aucune prise en attente',
      1 => '1 prise à confirmer',
      _ => '$due prises à confirmer',
    };
    return Container(
      padding: const EdgeInsets.all(AppSpace.x4),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.headerGradient(Theme.of(context).brightness),
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(icon: Icons.medication_rounded, background: c.action, foreground: c.onAction),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Rappels de médicaments', style: context.text.titleLarge),
                    Text(summary, style: context.text.bodySmall!.copyWith(color: c.inkSoft)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x4),
          AppButton(
            label: 'Ajouter un rappel',
            icon: Icons.add_rounded,
            compact: true,
            onPressed: () => ReminderFormSheet.show(context),
          ),
        ],
      ),
    );
  }
}

class _NotificationNotice extends ConsumerWidget {
  const _NotificationNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = switch (ref.watch(notificationStatusProvider)) {
      NotificationStatus.ok => null,
      NotificationStatus.denied =>
        'Vos rappels ne sonneront pas. Autorisez les notifications ici, '
            'ou dans les réglages du téléphone si rien ne s\'affiche.',
      NotificationStatus.failed => 'Vos rappels n\'ont pas pu être programmés sur ce téléphone.',
    };
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.x4),
      child: InlineNotice(
        tone: NoticeTone.warning,
        title: 'Notifications désactivées',
        message: message,
        action: AppButton(
          label: 'Activer les notifications',
          compact: true,
          variant: AppButtonVariant.secondary,
          onPressed: () => ref.read(remindersControllerProvider.notifier).enableNotifications(),
        ),
      ),
    );
  }
}
