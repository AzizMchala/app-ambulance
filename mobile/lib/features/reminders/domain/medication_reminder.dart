import 'package:flutter/foundation.dart';

enum ReminderFrequency {
  daily('DAILY'),
  weekly('WEEKLY');

  const ReminderFrequency(this.wire);

  final String wire;

  static ReminderFrequency fromWire(String value) => values.firstWhere((f) => f.wire == value);
}

/// Situation de la prise au moment présent.
enum DoseStatus { due, snoozed, upcoming, taken, paused }

@immutable
class TakenEntry {
  const TakenEntry({required this.takenAt, this.note = ''});

  final DateTime takenAt;
  final String note;

  factory TakenEntry.fromJson(Map<String, Object?> json) => TakenEntry(
    takenAt: DateTime.parse(json['takenAt']! as String).toLocal(),
    note: (json['note'] as String?) ?? '',
  );
}

/// Champs saisis par le patient pour créer ou modifier un rappel.
@immutable
class MedicationReminderInput {
  const MedicationReminderInput({
    required this.medicationName,
    required this.dosage,
    required this.scheduleTime,
    this.frequency = ReminderFrequency.daily,
    this.daysOfWeek = const [],
    this.instructions,
    this.isActive = true,
    this.snoozeGestureEnabled = true,
  });

  final String medicationName;
  final String dosage;

  /// Heure locale au format `HH:mm`.
  final String scheduleTime;
  final ReminderFrequency frequency;

  /// 1 = lundi ... 7 = dimanche, comme [DateTime.weekday].
  final List<int> daysOfWeek;
  final String? instructions;
  final bool isActive;
  final bool snoozeGestureEnabled;

  Map<String, Object?> toJson() => {
    'medicationName': medicationName.trim(),
    'dosage': dosage.trim(),
    'scheduleTime': scheduleTime,
    'frequency': frequency.wire,
    'daysOfWeek': frequency == ReminderFrequency.weekly ? daysOfWeek : const <int>[],
    'instructions': instructions?.trim(),
    'isActive': isActive,
    'snoozeGestureEnabled': snoozeGestureEnabled,
  };
}

@immutable
class MedicationReminder {
  const MedicationReminder({
    required this.id,
    required this.medicationName,
    required this.dosage,
    required this.scheduleTime,
    required this.createdAt,
    this.frequency = ReminderFrequency.daily,
    this.daysOfWeek = const [],
    this.instructions,
    this.isActive = true,
    this.snoozeGestureEnabled = true,
    this.snoozedUntil,
    this.lastTakenAt,
    this.takenHistory = const [],
  });

  /// Une prise confirmée jusqu'à 4 h avant l'heure compte pour cette prise.
  static const Duration earlyWindow = Duration(hours: 4);

  /// Après 12 h sans confirmation, l'écran passe à la prise suivante.
  static const Duration dueWindow = Duration(hours: 12);

  final String id;
  final String medicationName;
  final String dosage;
  final String scheduleTime;
  final ReminderFrequency frequency;
  final List<int> daysOfWeek;
  final String? instructions;
  final bool isActive;
  final bool snoozeGestureEnabled;
  final DateTime? snoozedUntil;
  final DateTime? lastTakenAt;
  final List<TakenEntry> takenHistory;
  final DateTime createdAt;

  int get hour => int.parse(scheduleTime.substring(0, 2));
  int get minute => int.parse(scheduleTime.substring(3, 5));

  List<int> get activeWeekdays =>
      frequency == ReminderFrequency.daily ? const [1, 2, 3, 4, 5, 6, 7] : daysOfWeek;

  DateTime _onDay(DateTime day, int offset) => DateTime(day.year, day.month, day.day + offset, hour, minute);

  /// Prochaine prise strictement après [now].
  DateTime? nextOccurrence(DateTime now) {
    for (var offset = 0; offset <= 7; offset++) {
      final candidate = _onDay(now, offset);
      if (candidate.isAfter(now) && activeWeekdays.contains(candidate.weekday)) return candidate;
    }
    return null;
  }

  /// Dernière prise prévue, à [now] ou avant.
  DateTime? previousOccurrence(DateTime now) {
    for (var offset = 0; offset >= -7; offset--) {
      final candidate = _onDay(now, offset);
      if (!candidate.isAfter(now) && activeWeekdays.contains(candidate.weekday)) return candidate;
    }
    return null;
  }

  bool _isTakenFor(DateTime occurrence) {
    final taken = lastTakenAt;
    return taken != null && !taken.isBefore(occurrence.subtract(earlyWindow));
  }

  /// Prochaine prise si elle a déjà été confirmée en avance, sinon `null`.
  DateTime? doseTakenEarly(DateTime now) {
    final next = nextOccurrence(now);
    return next != null && _isTakenFor(next) ? next : null;
  }

  DoseStatus statusAt(DateTime now) {
    if (!isActive) return DoseStatus.paused;
    if (doseTakenEarly(now) != null) return DoseStatus.taken;

    final previous = previousOccurrence(now);
    if (previous == null || previous.isBefore(createdAt) || now.difference(previous) >= dueWindow) {
      return DoseStatus.upcoming;
    }
    if (_isTakenFor(previous)) return DoseStatus.taken;
    if (snoozedUntil?.isAfter(now) ?? false) return DoseStatus.snoozed;
    return DoseStatus.due;
  }

  MedicationReminderInput toInput({bool? isActive}) => MedicationReminderInput(
    medicationName: medicationName,
    dosage: dosage,
    scheduleTime: scheduleTime,
    frequency: frequency,
    daysOfWeek: daysOfWeek,
    instructions: instructions,
    isActive: isActive ?? this.isActive,
    snoozeGestureEnabled: snoozeGestureEnabled,
  );

  static DateTime? _date(Object? value) => value == null ? null : DateTime.parse(value as String).toLocal();

  factory MedicationReminder.fromJson(Map<String, Object?> json) => MedicationReminder(
    id: json['id']! as String,
    medicationName: json['medicationName']! as String,
    dosage: json['dosage']! as String,
    scheduleTime: json['scheduleTime']! as String,
    frequency: ReminderFrequency.fromWire(json['frequency']! as String),
    daysOfWeek: (json['daysOfWeek']! as List).cast<int>(),
    instructions: json['instructions'] as String?,
    isActive: json['isActive']! as bool,
    snoozeGestureEnabled: json['snoozeGestureEnabled']! as bool,
    snoozedUntil: _date(json['snoozedUntil']),
    lastTakenAt: _date(json['lastTakenAt']),
    takenHistory: (json['takenHistory']! as List)
        .map((e) => TakenEntry.fromJson((e! as Map).cast<String, Object?>()))
        .toList(),
    createdAt: _date(json['createdAt'])!,
  );
}
