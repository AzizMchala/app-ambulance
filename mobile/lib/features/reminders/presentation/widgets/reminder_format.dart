import '../../../../core/utils/formatters.dart';
import '../../domain/medication_reminder.dart';

const weekdayShortNames = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];

String frequencyLabel(MedicationReminder reminder) => reminder.frequency == ReminderFrequency.daily
    ? 'Tous les jours'
    : reminder.daysOfWeek.map((d) => weekdayShortNames[d - 1]).join(', ');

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
