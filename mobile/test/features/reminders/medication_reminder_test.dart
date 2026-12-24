import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/reminders/domain/medication_reminder.dart';

import 'reminder_fakes.dart';

void main() {
  // Jeudi 24 décembre 2026.
  DateTime at(int hour, [int minute = 0, int day = 24]) => DateTime(2026, 12, day, hour, minute);

  test('lit la réponse du serveur et convertit les dates en heure locale', () {
    final r = MedicationReminder.fromJson({
      'id': 'abc',
      'medicationName': 'Kardegic',
      'dosage': '75 mg',
      'scheduleTime': '08:30',
      'frequency': 'WEEKLY',
      'daysOfWeek': <Object?>[1, 4],
      'instructions': null,
      'isActive': true,
      'snoozeGestureEnabled': false,
      'snoozedUntil': null,
      'lastTakenAt': '2026-12-24T07:31:00.000Z',
      'takenHistory': <Object?>[
        {'takenAt': '2026-12-24T07:31:00.000Z', 'note': ''},
      ],
      'createdAt': '2026-12-01T07:00:00.000Z',
    });
    expect((r.hour, r.minute), (8, 30));
    expect(r.activeWeekdays, [1, 4]);
    expect(r.lastTakenAt!.isUtc, isFalse);
    expect(r.lastTakenAt!.toUtc(), DateTime.utc(2026, 12, 24, 7, 31));
    expect(r.takenHistory, hasLength(1));
  });

  test('n\'envoie les jours que pour une fréquence hebdomadaire', () {
    const input = MedicationReminderInput(
      medicationName: ' Doliprane ',
      dosage: '500 mg',
      scheduleTime: '08:00',
      daysOfWeek: [1, 2],
    );
    expect(input.toJson()['daysOfWeek'], isEmpty);
    expect(input.toJson()['medicationName'], 'Doliprane');
  });

  test('passe de à venir à à prendre exactement à l\'heure', () {
    final r = reminder();
    expect(r.statusAt(at(7, 59)), DoseStatus.upcoming);
    expect(r.statusAt(at(8)), DoseStatus.due);
    expect(r.statusAt(at(19, 59)), DoseStatus.due);
    expect(r.statusAt(at(20)), DoseStatus.upcoming);
  });

  test('un rappel du soir reste à prendre après minuit', () {
    expect(reminder(time: '22:00').statusAt(at(0, 30, 25)), DoseStatus.due);
  });

  test('une prise confirmée compte pour la bonne prise', () {
    expect(reminder(lastTakenAt: at(8, 5)).statusAt(at(9)), DoseStatus.taken);
    // Prise un peu en avance.
    expect(reminder(lastTakenAt: at(7, 40)).statusAt(at(7, 45)), DoseStatus.taken);
    expect(reminder(lastTakenAt: at(7, 40)).statusAt(at(8, 30)), DoseStatus.taken);
    // La prise d'hier ne valide pas celle d'aujourd'hui.
    expect(reminder(lastTakenAt: at(8, 5, 23)).statusAt(at(9)), DoseStatus.due);
    // Une prise du soir confirmée après minuit ne valide pas le soir suivant.
    expect(reminder(time: '20:00', lastTakenAt: at(0, 30)).statusAt(at(20, 1)), DoseStatus.due);
  });

  test('un report suspend le rappel puis il redevient à prendre', () {
    final r = reminder(snoozedUntil: at(8, 15));
    expect(r.statusAt(at(8, 10)), DoseStatus.snoozed);
    expect(r.statusAt(at(8, 15)), DoseStatus.due);
  });

  test('un rappel créé après l\'heure commence le lendemain', () {
    final r = reminder(createdAt: at(14));
    expect(r.statusAt(at(14, 1)), DoseStatus.upcoming);
    expect(r.nextOccurrence(at(14, 1)), at(8, 0, 25));
  });

  test('respecte les jours choisis et la pause', () {
    final monday = reminder(frequency: ReminderFrequency.weekly, days: [1]);
    expect(monday.statusAt(at(9)), DoseStatus.upcoming);
    expect(monday.nextOccurrence(at(9)), at(8, 0, 28));
    final thursday = reminder(frequency: ReminderFrequency.weekly, days: [4]);
    expect(thursday.nextOccurrence(at(9)), at(8, 0, 31));
    expect(reminder(isActive: false).statusAt(at(9)), DoseStatus.paused);
  });
}
