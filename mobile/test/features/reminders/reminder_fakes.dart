import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/reminders/data/local_notification_service.dart';
import 'package:urgences_medicales/features/reminders/data/reminders_repository.dart';
import 'package:urgences_medicales/features/reminders/domain/medication_reminder.dart';

MedicationReminder reminder({
  String id = '65f1a2b3c4d5e6f708091001',
  String name = 'Doliprane',
  String time = '08:00',
  ReminderFrequency frequency = ReminderFrequency.daily,
  List<int> days = const [],
  DateTime? start,
  DateTime? end,
  bool isActive = true,
  bool gesture = true,
  DateTime? snoozedUntil,
  DateTime? lastTakenAt,
  List<TakenEntry> history = const [],
  DateTime? createdAt,
}) => MedicationReminder(
  id: id,
  medicationName: name,
  dosage: '500 mg',
  scheduleTime: time,
  frequency: frequency,
  daysOfWeek: days,
  startDate: start,
  endDate: end,
  isActive: isActive,
  snoozeGestureEnabled: gesture,
  snoozedUntil: snoozedUntil,
  lastTakenAt: lastTakenAt,
  takenHistory: history,
  createdAt: createdAt ?? DateTime(2026, 1, 1),
);

class FakeSession extends SessionController {
  FakeSession(this.user);

  final AuthUser? user;

  @override
  Future<AuthUser?> build() async => user;
}

const patient = AuthUser(id: 'u1', fullName: 'Patient Test', email: 'patient@test.tn', role: 'PATIENT');

/// Reproduit les règles du serveur en mémoire et note les appels reçus.
class FakeRemindersRepository implements RemindersRepository {
  FakeRemindersRepository([List<MedicationReminder> initial = const []]) : items = [...initial];

  final List<MedicationReminder> items;
  final List<String> calls = [];
  AppFailure? failure;

  void _call(String name) {
    calls.add(name);
    if (failure != null) throw failure!;
  }

  MedicationReminder _store(
    MedicationReminder old,
    MedicationReminderInput input, {
    DateTime? snoozedUntil,
    DateTime? lastTakenAt,
    List<TakenEntry>? history,
  }) {
    final updated = MedicationReminder(
      id: old.id,
      medicationName: input.medicationName,
      dosage: input.dosage,
      scheduleTime: input.scheduleTime,
      frequency: input.frequency,
      daysOfWeek: input.daysOfWeek,
      startDate: input.startDate,
      endDate: input.endDate,
      instructions: input.instructions,
      isActive: input.isActive,
      snoozeGestureEnabled: input.snoozeGestureEnabled,
      snoozedUntil: snoozedUntil,
      lastTakenAt: lastTakenAt ?? old.lastTakenAt,
      takenHistory: history ?? old.takenHistory,
      createdAt: old.createdAt,
    );
    final index = items.indexWhere((r) => r.id == old.id);
    index < 0 ? items.add(updated) : items[index] = updated;
    return updated;
  }

  MedicationReminder _find(String id) => items.firstWhere((r) => r.id == id);

  @override
  Future<List<MedicationReminder>> list() async {
    _call('list');
    return [...items];
  }

  @override
  Future<MedicationReminder> create(MedicationReminderInput input) async {
    _call('create');
    return _store(reminder(id: 'new-${items.length}', createdAt: DateTime.now()), input);
  }

  @override
  Future<MedicationReminder> update(String id, MedicationReminderInput input) async {
    _call('update');
    return _store(_find(id), input);
  }

  @override
  Future<void> delete(String id) async {
    _call('delete');
    items.removeWhere((r) => r.id == id);
  }

  @override
  Future<MedicationReminder> confirmIntake(String id) async {
    _call('confirm');
    final old = _find(id);
    final now = DateTime.now();
    return _store(old, old.toInput(), lastTakenAt: now, history: [...old.takenHistory, TakenEntry(takenAt: now)]);
  }

  @override
  Future<MedicationReminder> snooze(String id) async {
    _call('snooze');
    final old = _find(id);
    return _store(old, old.toInput(), snoozedUntil: DateTime.now().add(const Duration(minutes: 10)));
  }
}

class FakeNotifications implements LocalNotificationService {
  bool enabled = true;
  bool grantOnRequest = true;
  bool failing = false;
  int permissionRequests = 0;
  int cancelAllCalls = 0;
  final List<String> cancelled = [];
  final List<List<MedicationReminder>> synced = [];

  @override
  Future<bool> areEnabled() async => enabled;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return enabled = grantOnRequest;
  }

  @override
  Future<void> sync(List<MedicationReminder> reminders) async {
    if (failing) throw StateError('alarme refusée');
    synced.add(reminders);
  }

  @override
  Future<void> cancelFor(String reminderId) async => cancelled.add(reminderId);

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}
