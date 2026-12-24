import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:proximity_sensor/proximity_sensor.dart';

import '../presentation/controllers/privacy_shield_controller.dart';

/// État détaillé provenant des capteurs matériels de confidentialité.
@immutable
class PrivacySensorReading {
  const PrivacySensorReading({
    required this.masked,
    this.proximityNear = false,
    this.tiltMasked = false,
    this.sensorSummary = '',
  });

  final bool masked;
  final bool proximityNear;
  final bool tiltMasked;
  final String sensorSummary;
}

/// Interface abstraite des capteurs de confidentialité (proximité + inclinaison).
abstract class ProximitySensorService {
  Future<bool> isAvailable();

  Future<String> sensorSummary() async => '';

  /// Émet `true` lorsqu'un objet est proche ou que le téléphone est retourné/incliné.
  Stream<bool> watchIsNear();

  Stream<PrivacySensorReading> watchReading() =>
      watchIsNear().map((near) => PrivacySensorReading(masked: near, proximityNear: near));
}

/// Implémentation réelle : canal natif Android (Proximité + Accéléromètre) et `proximity_sensor` sur iOS.
class DeviceProximitySensorService implements ProximitySensorService {
  const DeviceProximitySensorService();

  static const _eventChannel = EventChannel('najd_alerte/privacy_sensor');
  static const _methodChannel = MethodChannel('najd_alerte/privacy_sensor_info');

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;
  bool get _isIOS => !kIsWeb && Platform.isIOS;

  @override
  Future<bool> isAvailable() async {
    if (_isAndroid) {
      try {
        final info = await _methodChannel.invokeMapMethod<String, Object?>('getInfo');
        return (info?['available'] as bool?) ?? false;
      } catch (_) {
        return false;
      }
    }
    if (_isIOS) {
      try {
        return await ProximitySensor.isProximitySensorAvailable();
      } catch (_) {
        return false;
      }
    }
    return false;
  }

  @override
  Future<String> sensorSummary() async {
    if (!_isAndroid) return '';
    try {
      final info = await _methodChannel.invokeMapMethod<String, Object?>('getInfo');
      return (info?['summary'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  @override
  Stream<bool> watchIsNear() => watchReading().map((r) => r.masked).distinct();

  @override
  Stream<PrivacySensorReading> watchReading() {
    if (_isAndroid) {
      try {
        return _eventChannel
            .receiveBroadcastStream()
            .map((event) {
              if (event is Map) {
                final map = event.cast<Object?, Object?>();
                return PrivacySensorReading(
                  masked: (map['masked'] as bool?) ?? false,
                  proximityNear: (map['proximityNear'] as bool?) ?? false,
                  tiltMasked: (map['tiltMasked'] as bool?) ?? false,
                  sensorSummary: (map['summary'] as String?) ?? '',
                );
              }
              return const PrivacySensorReading(masked: false);
            })
            .handleError((Object _) {});
      } catch (_) {
        return const Stream<PrivacySensorReading>.empty();
      }
    }
    if (_isIOS) {
      try {
        return ProximitySensor.events
            .map((event) => PrivacySensorReading(masked: event > 0, proximityNear: event > 0))
            .handleError((Object _) {});
      } catch (_) {
        return const Stream<PrivacySensorReading>.empty();
      }
    }
    return const Stream<PrivacySensorReading>.empty();
  }
}

final proximitySensorServiceProvider = Provider<ProximitySensorService>(
  (ref) => const DeviceProximitySensorService(),
);

final proximitySensorAvailableProvider = FutureProvider<bool>((ref) {
  return ref.watch(proximitySensorServiceProvider).isAvailable();
});

final privacySensorSummaryProvider = FutureProvider<String>((ref) {
  return ref.watch(proximitySensorServiceProvider).sensorSummary();
});

/// État simulé manuel (utile sur émulateur/desktop ou pour tester le bouclier à l'écran).
class SimulatedProximityNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
  void setNear(bool near) => state = near;
}

final simulatedProximityProvider = NotifierProvider<SimulatedProximityNotifier, bool>(
  SimulatedProximityNotifier.new,
);

/// Flux temps réel détaillé des capteurs (matériel Android/iOS).
final privacySensorReadingProvider = StreamProvider<PrivacySensorReading>((ref) {
  final shieldEnabled = ref.watch(privacyShieldEnabledProvider);
  if (!shieldEnabled) {
    return Stream<PrivacySensorReading>.value(const PrivacySensorReading(masked: false));
  }
  final service = ref.watch(proximitySensorServiceProvider);
  return service.watchReading();
});

/// Flux booléen temps réel indiquant si le capteur détecte une proximité ou inclinaison.
final proximityNearStreamProvider = StreamProvider<bool>((ref) {
  final shieldEnabled = ref.watch(privacyShieldEnabledProvider);
  if (!shieldEnabled) {
    return Stream<bool>.value(false);
  }
  final service = ref.watch(proximitySensorServiceProvider);
  return service.watchIsNear();
});

/// État combiné final : `true` si le bouclier doit masquer les données médicales maintenant.
final isPrivacyShieldMaskedProvider = Provider<bool>((ref) {
  final enabled = ref.watch(privacyShieldEnabledProvider);
  if (!enabled) return false;
  final readingMasked = ref.watch(privacySensorReadingProvider).value?.masked ?? false;
  final boolMasked = ref.watch(proximityNearStreamProvider).value ?? false;
  final simulatedNear = ref.watch(simulatedProximityProvider);
  return readingMasked || boolMasked || simulatedNear;
});
