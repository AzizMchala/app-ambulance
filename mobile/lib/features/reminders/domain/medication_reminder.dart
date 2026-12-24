import 'package:flutter/foundation.dart';

enum ReminderFrequency {
  daily('DAILY'),
  weekly('WEEKLY');

  const ReminderFrequency(this.wire);

  final String wire;

  static ReminderFrequency fromWire(String value) => values.firstWhere((f) => f.wire == value);
}

/// Situation de la prise au moment présent.
enum DoseStatus { due, snoozed, upcoming, taken, paused, finished }

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Ajoute des jours de calendrier, sans décalage au changement d'heure.
DateTime addDays(DateTime day, int days) => DateTime(day.year, day.month, day.day + days);

/// Nombre de jours de calendrier de [from] à [to].
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

String? _wireDay(DateTime? d) => d == null
    ? null
    : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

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
    this.startDate,
    this.endDate,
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

  /// Premier et dernier jour inclus. Les deux à `null` = traitement continu.
  final DateTime? startDate;
  final DateTime? endDate;
  final String? instructions;
  final bool isActive;
  final bool snoozeGestureEnabled;

  Map<String, Object?> toJson() => {
    'medicationName': medicationName.trim(),
    'dosage': dosage.trim(),
    'scheduleTime': scheduleTime,
    'frequency': frequency.wire,
    'daysOfWeek': frequency == ReminderFrequency.weekly ? daysOfWeek : const <int>[],
    'startDate': _wireDay(startDate),
    'endDate': _wireDay(endDate),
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
    this.startDate,
    this.endDate,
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

  /// Premier et dernier jour inclus. Les deux à `null` = traitement continu.
  final DateTime? startDate;
  final DateTime? endDate;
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

  bool get isLimited => startDate != null && endDate != null;

  /// Nombre total de jours du traitement limité, premier et dernier inclus.
  int get totalDays => daysBetween(startDate!, endDate!) + 1;

  /// Jour en cours du traitement : 1 le premier jour, 0 ou moins avant le début.
  int treatmentDay(DateTime now) => daysBetween(startDate!, now) + 1;

  bool _covers(DateTime day) =>
      !isLimited || (daysBetween(startDate!, day) >= 0 && daysBetween(day, endDate!) >= 0);

  /// Heures de prise à partir de [now], pendant [days] jours de calendrier au plus.
  Iterable<DateTime> dosesFrom(DateTime now, {int days = 366}) sync* {
    final base = isLimited && startDate!.isAfter(now) ? startDate! : now;
    for (var offset = 0; offset < days; offset++) {
      final dose = _onDay(base, offset);
      if (!_covers(dose)) return;
      if (dose.isAfter(now) && activeWeekdays.contains(dose.weekday)) yield dose;
    }
  }

  /// Dernier jour si le traitement est prolongé de [days] jours.
  ///
  /// Un traitement déjà terminé reprend à la prochaine heure de prise : les jours sans prise ne comptent pas.
  DateTime extendedEnd(DateTime now, int days) {
    final resume = addDays(now, _onDay(now, 0).isAfter(now) ? 0 : 1);
    final first = addDays(endDate!, 1);
    return addDays(first.isBefore(resume) && nextOccurrence(now) == null ? resume : first, days - 1);
  }

  DateTime _onDay(DateTime day, int offset) => DateTime(day.year, day.month, day.day + offset, hour, minute);

  /// Prochaine prise strictement après [now].
  DateTime? nextOccurrence(DateTime now) {
    final doses = dosesFrom(now, days: 8).iterator;
    return doses.moveNext() ? doses.current : null;
  }

  /// Dernière prise prévue, à [now] ou avant.
  DateTime? previousOccurrence(DateTime now) {
    for (var offset = 0; offset >= -7; offset--) {
      final candidate = _onDay(now, offset);
      if (_covers(candidate) && !candidate.isAfter(now) && activeWeekdays.contains(candidate.weekday)) return candidate;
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
    final noMoreDoses = isLimited && nextOccurrence(now) == null;
    final afterLastDay = noMoreDoses && daysBetween(endDate!, now) > 0;
    if (!isActive) return afterLastDay ? DoseStatus.finished : DoseStatus.paused;
    if (doseTakenEarly(now) != null) return DoseStatus.taken;

    final previous = previousOccurrence(now);
    if (previous == null || previous.isBefore(createdAt) || now.difference(previous) >= dueWindow) {
      return noMoreDoses ? DoseStatus.finished : DoseStatus.upcoming;
    }
    if (_isTakenFor(previous)) return afterLastDay ? DoseStatus.finished : DoseStatus.taken;
    if (snoozedUntil?.isAfter(now) ?? false) return DoseStatus.snoozed;
    return DoseStatus.due;
  }

  MedicationReminderInput toInput({bool? isActive, DateTime? endDate}) => MedicationReminderInput(
    medicationName: medicationName,
    dosage: dosage,
    scheduleTime: scheduleTime,
    frequency: frequency,
    daysOfWeek: daysOfWeek,
    startDate: startDate,
    endDate: endDate ?? this.endDate,
    instructions: instructions,
    isActive: isActive ?? this.isActive,
    snoozeGestureEnabled: snoozeGestureEnabled,
  );

  static DateTime? _date(Object? value) => value == null ? null : DateTime.parse(value as String).toLocal();

  /// `AAAA-MM-JJ` désigne un jour local, sans conversion de fuseau.
  static DateTime? _day(Object? value) => value == null ? null : DateTime.parse(value as String);

  factory MedicationReminder.fromJson(Map<String, Object?> json) => MedicationReminder(
    id: json['id']! as String,
    medicationName: json['medicationName']! as String,
    dosage: json['dosage']! as String,
    scheduleTime: json['scheduleTime']! as String,
    frequency: ReminderFrequency.fromWire(json['frequency']! as String),
    daysOfWeek: (json['daysOfWeek']! as List).cast<int>(),
    startDate: _day(json['startDate']),
    endDate: _day(json['endDate']),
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
