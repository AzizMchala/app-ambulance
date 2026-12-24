import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/reminders/data/accelerometer_snooze_service.dart';

void main() {
  final start = DateTime(2026, 12, 24, 8);

  /// Joue des mesures (z, durée en ms) toutes les 100 ms et compte les gestes reconnus.
  int play(List<(double, int)> steps) {
    final detector = FaceDownDetector();
    var at = start;
    var count = 0;
    for (final (z, duration) in steps) {
      for (var t = 0; t < duration; t += 100) {
        if (detector.add(z, at)) count++;
        at = at.add(const Duration(milliseconds: 100));
      }
    }
    return count;
  }

  test('retourné plus de 1 s : un seul geste, même si le téléphone reste retourné', () {
    expect(play([(9.8, 500), (-9.8, 5000)]), 1);
  });

  test('retourné moins de 1 s : aucun geste', () {
    expect(play([(9.8, 500), (-9.8, 900), (9.8, 500)]), 0);
  });

  test('un passage bref par une autre position remet le compteur à zéro', () {
    expect(play([(9.8, 500), (-9.8, 700), (-5, 100), (-9.8, 700)]), 0);
  });

  test('déjà posé face vers le bas à l\'ouverture : aucun geste', () {
    expect(play([(-9.8, 5000)]), 0);
  });

  test('il faut relever le téléphone pour refaire le geste', () {
    expect(play([(9.8, 500), (-9.8, 2000), (9.8, 500), (-9.8, 2000)]), 2);
  });
}
