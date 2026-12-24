import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/reminders/data/local_notification_service.dart';
import 'package:urgences_medicales/features/reminders/domain/medication_reminder.dart';

import 'reminder_fakes.dart';

void main() {
  // Jeudi 24 décembre 2026.
  DateTime at(int hour, [int minute = 0, int day = 24]) => DateTime(2026, 12, day, hour, minute);

  test('tous les jours : une répétition par jour de la semaine, dès la prochaine heure', () {
    for (final (now, first) in [(at(7), at(8)), (at(8), at(8, 0, 25)), (at(9), at(8, 0, 25))]) {
      final plan = planNotifications(reminder(), now);
      expect(plan, hasLength(7));
      expect(plan.every((p) => p.repeatsWeekly), isTrue);
      expect(plan.map((p) => p.at.weekday).toSet(), hasLength(7));
      expect(plan.map((p) => p.id).toSet(), hasLength(7));
      expect(plan.first.at, first);
      expect(plan.every((p) => p.at.hour == 8 && p.at.isAfter(now)), isTrue);
    }
  });

  test('certains jours : seulement les jours choisis', () {
    final r = reminder(frequency: ReminderFrequency.weekly, days: [1, 4]);
    expect(planNotifications(r, at(9)).map((p) => p.at), [at(8, 0, 28), at(8, 0, 31)]);
  });

  test('en pause : aucune notification', () {
    expect(planNotifications(reminder(isActive: false, snoozedUntil: at(9)), at(8, 55)), isEmpty);
  });

  test('un report ajoute une seule notification à l\'heure reportée', () {
    final plan = planNotifications(reminder(snoozedUntil: at(8, 12)), at(8, 2));
    final once = plan.where((p) => !p.repeatsWeekly).toList();
    expect(plan, hasLength(8));
    expect(once.single.at, at(8, 12));
    expect(planNotifications(reminder(snoozedUntil: at(8, 12)), at(8, 13)), hasLength(7));
  });

  test('une prise confirmée en avance ne sonne pas aujourd\'hui mais sonne la semaine suivante', () {
    final plan = planNotifications(reminder(lastTakenAt: at(7, 40)), at(7, 41));
    expect(plan.any((p) => p.at == at(8)), isFalse);
    expect(plan.where((p) => p.repeatsWeekly), hasLength(6));
    expect(plan.where((p) => !p.repeatsWeekly).map((p) => p.at), [
      DateTime(2026, 12, 31, 8),
      DateTime(2027, 1, 7, 8),
      DateTime(2027, 1, 14, 8),
      DateTime(2027, 1, 21, 8),
    ]);
  });

  test('les identifiants tiennent sur 31 bits et diffèrent entre rappels', () {
    final a = notificationId('65f1a2b3c4d5e6f708091001', 11);
    final b = notificationId('65f1a2b3c4d5e6f708091002', 11);
    expect(a, isNot(b));
    expect(a, inInclusiveRange(0, 0x7fffffff));
    expect(a, notificationId('65f1a2b3c4d5e6f708091001', 11));
  });

  group('traitement limité', () {
    test('une notification par jour, aucune après le dernier jour ni répétition', () {
      final plan = planNotifications(reminder(start: at(0, 0, 25), end: at(0, 0, 31)), at(9));
      expect(plan.map((p) => p.at), [for (var day = 25; day <= 31; day++) at(8, 0, day)]);
      expect(plan.any((p) => p.repeatsWeekly), isFalse);
      expect(plan.map((p) => p.id).toSet(), hasLength(7));
      expect(planNotifications(reminder(start: at(0, 0, 10), end: at(0, 0, 24)), at(9)), isEmpty);
    });

    test('ne sonne pas pour une prise déjà confirmée en avance', () {
      final r = reminder(start: at(0, 0, 24), end: at(0, 0, 26), lastTakenAt: at(7, 40));
      expect(planNotifications(r, at(7, 41)).map((p) => p.at), [at(8, 0, 25), at(8, 0, 26)]);
    });

    test('garde le même identifiant pour une date d\'un jour à l\'autre', () {
      final r = reminder(start: at(0, 0, 24), end: at(0, 0, 31));
      final today = {for (final p in planNotifications(r, at(7))) p.at: p.id};
      for (final p in planNotifications(r, at(7, 0, 25))) {
        expect(today[p.at], p.id);
      }
    });

    test('long traitement : répétition au début, dates exactes avant la fin et avant le début', () {
      final long = reminder(start: at(0, 0, 24), end: DateTime(2027, 3, 31));
      expect(planNotifications(long, at(7)).every((p) => p.repeatsWeekly), isTrue);
      final nearEnd = planNotifications(long, DateTime(2027, 3, 4, 7));
      expect(nearEnd, hasLength(28));
      expect(nearEnd.any((p) => p.repeatsWeekly), isFalse);
      expect(nearEnd.map((p) => p.id).toSet(), hasLength(28));
      expect(nearEnd.last.at, DateTime(2027, 3, 31, 8));

      // Android ferait sonner une répétition avant la date de début.
      final future = planNotifications(reminder(start: DateTime(2027, 1, 20), end: DateTime(2027, 6, 1)), at(7));
      expect(future.first.at, DateTime(2027, 1, 20, 8));
      expect(future.any((p) => p.repeatsWeekly), isFalse);
    });
  });
}
