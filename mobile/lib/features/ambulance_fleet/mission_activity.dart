import 'dart:ui' show Offset;
import 'repository.dart';

enum ActivityMetric { duration, completed }

/// X est la fraction de la période écoulée, Y un cumul de secondes ou de missions.
class ActivityLine {
  ActivityLine(this.vehicle);
  final Item vehicle;
  final points = <Offset>[Offset.zero];
  double get total => points.last.dy;

  double valueAt(double fraction) {
    // Une clôture produit deux points à la même abscisse. Retenir le
    // dernier permet de lire la nouvelle valeur dès l'instant de clôture.
    final i = points.lastIndexWhere((p) => p.dx <= fraction);
    if (i < 0) return 0;
    if (i == points.length - 1) return total;
    final a = points[i], b = points[i + 1];
    return a.dy + (b.dy - a.dy) * (fraction - a.dx) / (b.dx - a.dx);
  }
}

List<ActivityLine> missionActivity(
  Item data, {
  required DateTime now,
  required Duration period,
  required ActivityMetric metric,
}) {
  final start = now.subtract(period);
  double x(DateTime t) =>
      t.difference(start).inMicroseconds / period.inMicroseconds;
  final lines = {
    for (final car in data.rows('vehicles')) car['id']: ActivityLine(car),
  };
  final spans = <int, List<({DateTime from, DateTime to})>>{};
  for (final mission in data.rows('missions')) {
    final id = mission['ambulance_id'];
    if (id is! int || !lines.containsKey(id)) continue;
    final completed = mission['status'] == 'COMPLETED';
    if (mission['status'] == 'CANCELLED' ||
        (!completed && mission['active_flag'] != 1)) {
      continue;
    }
    if (!completed && metric == ActivityMetric.completed) continue;
    final assigned = DateTime.tryParse(
      mission['assigned_at']?.toString() ?? '',
    );
    final end = completed
        ? DateTime.tryParse(mission['completed_at']?.toString() ?? '')
        : now;
    if (assigned == null ||
        end == null ||
        end.isAfter(now) ||
        end.isBefore(assigned) ||
        !end.isAfter(start)) {
      continue;
    }
    (spans[id] ??= []).add((
      from: assigned.isBefore(start) ? start : assigned,
      to: end,
    ));
  }
  for (final entry in spans.entries) {
    final line = lines[entry.key]!;
    final intervals = entry.value..sort((a, b) => a.to.compareTo(b.to));
    var last = start;
    for (final interval in intervals) {
      final end = x(interval.to);
      if (metric == ActivityMetric.completed) {
        line.points.add(Offset(end, line.total));
        line.points.add(Offset(end, line.total + 1));
      } else {
        // Ne jamais imputer deux fois un chevauchement au même véhicule.
        final from = interval.from.isBefore(last) ? last : interval.from;
        if (!interval.to.isAfter(from)) continue;
        line.points.add(Offset(x(from), line.total));
        final seconds =
            interval.to.difference(from).inMicroseconds /
            Duration.microsecondsPerSecond;
        line.points.add(Offset(end, line.total + seconds));
        last = interval.to;
      }
    }
  }
  for (final line in lines.values) {
    line.points.add(Offset(1, line.total));
  }
  return lines.values.toList()..sort((a, b) {
    final byValue = b.total.compareTo(a.total);
    return byValue != 0
        ? byValue
        : (a.vehicle['label'] as String).compareTo(
            b.vehicle['label'] as String,
          );
  });
}
