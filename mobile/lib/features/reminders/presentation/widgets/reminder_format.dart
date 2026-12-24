import '../../../../core/utils/formatters.dart';
import '../../domain/medication_reminder.dart';

const weekdayShortNames = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

String frequencyLabel(MedicationReminder reminder) => reminder.frequency == ReminderFrequency.daily
    ? 'Tous les jours'
    : reminder.daysOfWeek.map((d) => weekdayShortNames[d - 1]).join(', ');

/// « Jour 3 sur 7 », « Dernier jour » ou les dates du traitement avant et après.
String treatmentLabel(MedicationReminder reminder, DateTime now) {
  final day = reminder.treatmentDay(now);
  final total = reminder.totalDays;
  final end = Formatters.date(reminder.endDate!);
  if (day < 1) return 'Commence le ${Formatters.date(reminder.startDate!)} • ${dayCount(total)}';
  if (reminder.statusAt(now) == DoseStatus.finished || day > total) {
    return 'Du ${Formatters.date(reminder.startDate!)} au $end';
  }
  return day == total ? 'Dernier jour • $day sur $total' : 'Jour $day sur $total • fin le $end';
}

String dayCount(int days) => days == 1 ? '1 jour' : '$days jours';

/// « aujourd'hui à 08:00 », « demain à 08:00 », « hier à 08:00 » ou « le 3 mars 2027 à 08:00 ».
String dayAndTime(DateTime date, DateTime now) {
  final dayGap = DateTime.utc(date.year, date.month, date.day)
      .difference(DateTime.utc(now.year, now.month, now.day))
      .inDays;
  final day = switch (dayGap) {
    0 => 'aujourd\'hui',
    1 => 'demain',
    -1 => 'hier',
    _ => 'le ${Formatters.date(date)}',
  };
  return '$day à ${Formatters.time(date)}';
}
