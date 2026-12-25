import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';

/// Formats d'affichage communs (dates, heures et durées relatives en français).
abstract final class Formatters {
  static String date(DateTime d, [String locale = 'fr']) => DateFormat('d MMM y', locale).format(d);

  static String dateLong(DateTime d, [String locale = 'fr']) => DateFormat('d MMMM y', locale).format(d);

  static String dateFull(DateTime d, [String locale = 'fr']) => DateFormat('EEEE d MMMM y', locale).format(d);

  static String monthYear(DateTime d, [String locale = 'fr']) {
    final s = DateFormat('MMMM y', locale).format(d);
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  }

  /// Cinq décimales : environ un mètre, assez pour les secours sans fausse précision.
  static String coordinates(double latitude, double longitude) =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  /// Retire les numéros internes des messages du serveur.
  static String sosMessage(String message) => message.replaceAllMapped(
        RegExp(r'\b(Mission|SOS)\s*#\d+\b', caseSensitive: false),
        (match) => match[1]!,
      );

  static String time(DateTime d, [String locale = 'fr']) => DateFormat('HH:mm', locale).format(d);

  static String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  static int computeAge(DateTime birthDate, {DateTime? now}) {
    final today = now ?? DateTime.now();
    var age = today.year - birthDate.year;
    if (today.month < birthDate.month || (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  static String relative(AppLocalizations l, DateTime d, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(d);
    if (diff.inMinutes < 1) return l.relativeNow;
    if (diff.inMinutes < 60) return l.relativeMinutes(diff.inMinutes);
    if (diff.inHours < 24) return l.relativeHours(diff.inHours);
    return l.relativeAt('${date(d)} · ${time(d)}');
  }
}
