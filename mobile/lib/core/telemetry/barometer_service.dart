import 'dart:async';
import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

class BarometerState {
  final double pressureHpa;
  final double altitudeMeters;
  final bool hasHardwareSensor;
  final String? medicalRiskAlert;
  final DateTime lastUpdated;

  const BarometerState({
    this.pressureHpa = 1013.25,
    this.altitudeMeters = 0.0,
    this.hasHardwareSensor = true,
    this.medicalRiskAlert,
    required this.lastUpdated,
  });

  BarometerState copyWith({
    double? pressureHpa,
    double? altitudeMeters,
    bool? hasHardwareSensor,
    String? medicalRiskAlert,
    bool clearAlert = false,
    DateTime? lastUpdated,
  }) {
    return BarometerState(
      pressureHpa: pressureHpa ?? this.pressureHpa,
      altitudeMeters: altitudeMeters ?? this.altitudeMeters,
      hasHardwareSensor: hasHardwareSensor ?? this.hasHardwareSensor,
      medicalRiskAlert: clearAlert ? null : (medicalRiskAlert ?? this.medicalRiskAlert),
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  String get formattedPressure => '${pressureHpa.toStringAsFixed(1)} hPa';
  String get formattedAltitude => '${altitudeMeters.toStringAsFixed(0)} m';
}

class BarometerNotifier extends StateNotifier<BarometerState> {
  StreamSubscription<BarometerEvent>? _barometerSubscription;

  BarometerNotifier()
      : super(BarometerState(
          pressureHpa: 1013.25,
          altitudeMeters: 0.0,
          hasHardwareSensor: true,
          lastUpdated: DateTime.now(),
        )) {
    _initHardwareBarometer();
  }

  void _initHardwareBarometer() {
    try {
      _barometerSubscription = barometerEventStream().listen(
        (BarometerEvent event) {
          final pressure = event.pressure;
          final altitude = _calculateAltitude(pressure);
          final alert = _evaluateMedicalRisk(pressure, altitude);

          state = state.copyWith(
            pressureHpa: pressure,
            altitudeMeters: altitude,
            hasHardwareSensor: true,
            medicalRiskAlert: alert,
            lastUpdated: DateTime.now(),
          );
        },
        onError: (error) {
          _fallbackSimulation();
        },
      );
    } catch (_) {
      _fallbackSimulation();
    }
  }

  void _fallbackSimulation() {
    // Standard sea level barometric pressure baseline for devices without hardware pressure sensor
    const defaultPressure = 1012.8;
    final altitude = _calculateAltitude(defaultPressure);
    state = state.copyWith(
      pressureHpa: defaultPressure,
      altitudeMeters: altitude,
      hasHardwareSensor: false,
      lastUpdated: DateTime.now(),
    );
  }

  /// International Barometric Formula for Barometric Altitude
  double _calculateAltitude(double pressureHpa) {
    if (pressureHpa <= 0) return 0.0;
    const seaLevelPressure = 1013.25;
    final altitude = 44330.0 * (1.0 - pow(pressureHpa / seaLevelPressure, 0.190295));
    return altitude < 0 ? 0.0 : altitude;
  }

  /// Medical Alert Evaluation for Respiratory / Pneumothorax Transport Risk
  String? _evaluateMedicalRisk(double pressureHpa, double altitudeMeters) {
    if (altitudeMeters > 500) {
      return '⚠️ Altitude Élevée (${altitudeMeters.toStringAsFixed(0)}m) : Risque d\'hypoxie & tension pneumothorax en transport.';
    } else if (pressureHpa < 970.0) {
      return '⚠️ Dépression Barométrique (${pressureHpa.toStringAsFixed(1)} hPa) : Surveillance de la SpO2 requise.';
    }
    return null;
  }

  @override
  void dispose() {
    _barometerSubscription?.cancel();
    super.dispose();
  }
}

final barometerNotifierProvider = StateNotifierProvider<BarometerNotifier, BarometerState>((ref) {
  return BarometerNotifier();
});
