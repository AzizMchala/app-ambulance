import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/session_controller.dart';
import '../../data/local_notification_service.dart';
import '../../data/reminders_repository.dart';
import '../../domain/medication_reminder.dart';

/// Heure courante, rafraîchie pour qu'un rappel passe à « À prendre » sans action du patient.
class ReminderClock extends Notifier<DateTime> {
  @override
  DateTime build() {
    final timer = Timer.periodic(const Duration(seconds: 10), (_) => tick());
    ref.onDispose(timer.cancel);
    return DateTime.now();
  }

  void tick() => state = DateTime.now();
}

final reminderClockProvider = NotifierProvider.autoDispose<ReminderClock, DateTime>(ReminderClock.new);

enum NotificationStatus { ok, denied, failed }

class NotificationStatusController extends Notifier<NotificationStatus> {
  @override
  NotificationStatus build() => NotificationStatus.ok;

  void set(NotificationStatus value) => state = value;
}

/// Prévient le patient quand ses rappels ne peuvent pas sonner.
final notificationStatusProvider = NotifierProvider<NotificationStatusController, NotificationStatus>(
  NotificationStatusController.new,
);

class RemindersController extends AsyncNotifier<List<MedicationReminder>> {
  Future<void> _notificationQueue = Future<void>.value();

  RemindersRepository get _repository => ref.read(remindersRepositoryProvider);
  LocalNotificationService get _notifications => ref.read(localNotificationServiceProvider);

  @override
  Future<List<MedicationReminder>> build() async {
    final userId = ref.watch(sessionControllerProvider.select((s) => s.value?.id));
    // Session expirée : les notifications déjà programmées continuent de sonner.
    if (userId == null) return const [];
    final reminders = await _repository.list();
    unawaited(_sync(reminders));
    return reminders;
  }

  /// Recharge sans effacer la liste affichée si le serveur ne répond pas.
  Future<void> reload() async {
    final fresh = await _repository.list();
    state = AsyncData(fresh);
    await _sync(fresh);
  }

  Future<void> create(MedicationReminderInput input) async {
    final created = await _repository.create(input);
    await _enqueue(() async => await _notifications.requestPermission());
    await _apply([...?state.value, created]);
  }

  Future<void> edit(String id, MedicationReminderInput input) async {
    await _replace(await _repository.update(id, input));
  }

  Future<void> setActive(MedicationReminder reminder, bool isActive) =>
      edit(reminder.id, reminder.toInput(isActive: isActive));

  Future<void> delete(String id) async {
    await _repository.delete(id);
    await _enqueue(() => _notifications.cancelFor(id));
    await _apply([
      for (final r in state.value ?? const <MedicationReminder>[])
        if (r.id != id) r,
    ]);
  }

  /// Seul chemin qui enregistre une prise. Il est appelé uniquement par le bouton du patient.
  Future<void> confirmIntake(String id) async {
    await _replace(await _repository.confirmIntake(id));
  }

  /// Utilisé par le bouton « Reporter 10 min » et par le geste.
  Future<void> snooze(String id) async {
    await _replace(await _repository.snooze(id));
  }

  Future<void> enableNotifications() async {
    await _enqueue(() async => await _notifications.requestPermission());
    await _sync(state.value ?? const []);
  }

  Future<void> stopNotifications() => _enqueue(() => _notifications.cancelAll());

  Future<void> _replace(MedicationReminder updated) async {
    // Retire la notification encore affichée ; _apply reprogramme les suivantes.
    await _enqueue(() => _notifications.cancelFor(updated.id));
    await _apply([
      for (final r in state.value ?? const <MedicationReminder>[]) r.id == updated.id ? updated : r,
    ]);
  }

  Future<void> _apply(List<MedicationReminder> reminders) async {
    state = AsyncData(reminders);
    await _sync(reminders);
  }

  Future<void> _sync(List<MedicationReminder> reminders) => _enqueue(() async {
    await _notifications.sync(reminders);
    final enabled = await _notifications.areEnabled();
    if (ref.mounted) {
      ref.read(notificationStatusProvider.notifier).set(enabled ? NotificationStatus.ok : NotificationStatus.denied);
    }
  });

  /// Exécute les opérations une par une. Un échec est signalé à l'écran sans annuler l'action du patient.
  Future<void> _enqueue(Future<void> Function() operation) {
    return _notificationQueue = _notificationQueue.then((_) async {
      try {
        await operation();
      } catch (e) {
        debugPrint('Notifications E5 : $e');
        if (ref.mounted) ref.read(notificationStatusProvider.notifier).set(NotificationStatus.failed);
      }
    });
  }
}

final remindersControllerProvider = AsyncNotifierProvider<RemindersController, List<MedicationReminder>>(
  RemindersController.new,
);
