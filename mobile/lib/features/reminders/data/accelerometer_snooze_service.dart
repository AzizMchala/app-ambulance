import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Reconnaît « téléphone retourné face vers le bas pendant 1 s » à partir de l'axe Z.
///
/// Z vaut environ +9,8 m/s² écran vers le haut et -9,8 m/s² écran vers le bas.
class FaceDownDetector {
  static const double faceDownZ = -8;
  static const double releasedZ = -4;
  static const Duration hold = Duration(seconds: 1);

  // Faux au départ : un téléphone déjà posé face vers le bas ne déclenche rien.
  bool _armed = false;
  DateTime? _since;

  /// Retourne `true` une seule fois par retournement.
  bool add(double z, DateTime at) {
    if (z > faceDownZ) {
      _since = null;
      if (z > releasedZ) _armed = true;
      return false;
    }
    if (!_armed) return false;
    final since = _since ??= at;
    if (at.difference(since) < hold) return false;
    _armed = false;
    return true;
  }
}

/// Geste facultatif : il sert uniquement à reporter, jamais à confirmer une prise.
abstract interface class AccelerometerSnoozeService {
  /// Émet un numéro croissant à chaque retournement reconnu.
  Stream<int> faceDownGestures();
}

class DeviceAccelerometerSnoozeService implements AccelerometerSnoozeService {
  const DeviceAccelerometerSnoozeService();

  @override
  Stream<int> faceDownGestures() async* {
    final detector = FaceDownDetector();
    var count = 0;
    // Sans accéléromètre, le flux échoue : le bouton « Reporter 10 min » reste disponible.
    final events = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).handleError((Object _) {});
    await for (final event in events) {
      if (detector.add(event.z, event.timestamp)) yield ++count;
    }
  }
}

final accelerometerSnoozeServiceProvider = Provider<AccelerometerSnoozeService>(
  (ref) => const DeviceAccelerometerSnoozeService(),
);

/// Le capteur n'est lu que tant que ce provider est écouté.
final faceDownGestureProvider = StreamProvider.autoDispose<int>(
  (ref) => ref.watch(accelerometerSnoozeServiceProvider).faceDownGestures(),
);
