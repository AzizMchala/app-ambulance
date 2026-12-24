import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../domain/medication_reminder.dart';

/// Notification à programmer, en heure locale.
@immutable
class PlannedNotification {
  const PlannedNotification({required this.id, required this.at, required this.repeatsWeekly});

  final int id;
  final DateTime at;
  final bool repeatsWeekly;
}

// Emplacements d'identifiants par rappel : 0-6 jours de la semaine, 7 report, 8-11 semaines suivantes.
const _idsPerReminder = 16;
const _snoozeSlot = 7;
const _followingWeeksSlot = 8;
const _followingWeeks = 4;

/// Identifiant Android stable (31 bits) calculé depuis l'identifiant MongoDB.
int notificationId(String reminderId, int slot) {
  var hash = 0x811c9dc5;
  for (final unit in reminderId.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return (hash & 0x07ffffff) * _idsPerReminder + slot;
}

/// Notifications nécessaires pour un rappel à l'instant [now].
///
/// Une répétition hebdomadaire Android ne peut pas sauter une seule date. Si la prochaine prise est
/// déjà confirmée en avance, son jour est donc programmé date par date à partir de la semaine suivante.
List<PlannedNotification> planNotifications(MedicationReminder reminder, DateTime now) {
  if (!reminder.isActive) return const [];
  final alreadyTaken = reminder.doseTakenEarly(now);
  final plan = <PlannedNotification>[];

  for (var offset = 0; offset <= 7; offset++) {
    final at = DateTime(now.year, now.month, now.day + offset, reminder.hour, reminder.minute);
    if (!at.isAfter(now) || !reminder.activeWeekdays.contains(at.weekday)) continue;
    // Le 8e jour ne sert que si l'heure d'aujourd'hui est déjà passée.
    if (offset == 7 && DateTime(now.year, now.month, now.day, reminder.hour, reminder.minute).isAfter(now)) continue;

    if (at == alreadyTaken) {
      for (var week = 1; week <= _followingWeeks; week++) {
        plan.add(
          PlannedNotification(
            id: notificationId(reminder.id, _followingWeeksSlot + week - 1),
            at: DateTime(at.year, at.month, at.day + 7 * week, at.hour, at.minute),
            repeatsWeekly: false,
          ),
        );
      }
    } else {
      plan.add(
        PlannedNotification(id: notificationId(reminder.id, at.weekday - 1), at: at, repeatsWeekly: true),
      );
    }
  }

  final snoozedUntil = reminder.snoozedUntil;
  if (snoozedUntil != null && snoozedUntil.isAfter(now)) {
    plan.add(
      PlannedNotification(id: notificationId(reminder.id, _snoozeSlot), at: snoozedUntil, repeatsWeekly: false),
    );
  }
  return plan;
}

abstract interface class LocalNotificationService {
  Future<bool> areEnabled();

  /// Demande la permission `POST_NOTIFICATIONS` (Android 13+).
  Future<bool> requestPermission();

  /// Aligne les notifications programmées sur [reminders].
  Future<void> sync(List<MedicationReminder> reminders);

  /// Retire la notification affichée et les alarmes d'un rappel.
  Future<void> cancelFor(String reminderId);

  /// Retire toutes les notifications du module E5, sans toucher à celles des autres modules.
  Future<void> cancelAll();
}

/// Implémentation Android. Les autres plateformes n'ont pas de notification dans ce module.
class DeviceLocalNotificationService implements LocalNotificationService {
  DeviceLocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const _payloadPrefix = 'e5:';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'e5_medication_reminders',
      'Rappels de médicaments',
      channelDescription: 'Notification à l\'heure de chaque prise',
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      // Le nom du médicament reste masqué sur l'écran verrouillé.
      visibility: NotificationVisibility.private,
    ),
  );

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _ready;

  bool get _supported => !kIsWeb && Platform.isAndroid;

  AndroidFlutterLocalNotificationsPlugin get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()!;

  Future<void> _init() => _ready ??= () async {
    tz_data.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_medication')),
    );
  }();

  /// Relu à chaque synchronisation : le patient peut changer de fuseau horaire.
  Future<void> _refreshTimezone() async {
    final info = await FlutterTimezone.getLocalTimezone();
    try {
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } on tz.LocationNotFoundException {
      tz.setLocalLocation(tz.UTC);
    }
  }

  @override
  Future<bool> areEnabled() async {
    if (!_supported) return true;
    await _init();
    return await _android.areNotificationsEnabled() ?? false;
  }

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return true;
    await _init();
    return await _android.requestNotificationsPermission() ?? false;
  }

  @override
  Future<void> sync(List<MedicationReminder> reminders) async {
    if (!_supported) return;
    await _init();
    await _refreshTimezone();

    final now = DateTime.now();
    final plans = {for (final r in reminders) r: planNotifications(r, now)};
    final wantedIds = {for (final plan in plans.values) ...plan.map((p) => p.id)};
    await _cancelPending(except: wantedIds);

    final exact = await _android.canScheduleExactNotifications() ?? false;
    for (final MapEntry(key: reminder, value: plan) in plans.entries) {
      final instructions = reminder.instructions;
      for (final item in plan) {
        await _plugin.zonedSchedule(
          id: item.id,
          title: 'C\'est l\'heure : ${reminder.medicationName}',
          body: [reminder.dosage, ?instructions].join(' • '),
          scheduledDate: tz.TZDateTime.from(item.at, tz.local),
          notificationDetails: _details,
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: item.repeatsWeekly ? DateTimeComponents.dayOfWeekAndTime : null,
          payload: '$_payloadPrefix${reminder.id}',
        );
      }
    }
  }

  @override
  Future<void> cancelFor(String reminderId) async {
    if (!_supported) return;
    await _init();
    for (var slot = 0; slot < _followingWeeksSlot + _followingWeeks; slot++) {
      await _plugin.cancel(id: notificationId(reminderId, slot));
    }
  }

  @override
  Future<void> cancelAll() async {
    if (!_supported) return;
    await _init();
    await _cancelPending();
  }

  Future<void> _cancelPending({Set<int> except = const {}}) async {
    for (final pending in await _plugin.pendingNotificationRequests()) {
      final isOurs = pending.payload?.startsWith(_payloadPrefix) ?? false;
      if (isOurs && !except.contains(pending.id)) await _plugin.cancel(id: pending.id);
    }
  }
}

final localNotificationServiceProvider = Provider<LocalNotificationService>(
  (ref) => DeviceLocalNotificationService(),
);
