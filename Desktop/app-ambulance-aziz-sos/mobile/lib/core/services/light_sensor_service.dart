import 'dart:async';
import 'package:flutter/foundation.dart';

enum LightLevel {
  /// Faible luminosité (< 50 lux).
  low,

  /// Luminosité normale (50 - 5000 lux).
  normal,

  /// Forte luminosité (> 5000 lux, ex. plein soleil).
  high,
}

@immutable
class LightSensorState {
  const LightSensorState({
    required this.lux,
    required this.level,
    required this.isAvailable,
    this.errorMessage,
  });

  const LightSensorState.fallback()
      : lux = 300,
        level = LightLevel.normal,
        isAvailable = false,
        errorMessage = null;

  final int lux;
  final LightLevel level;
  final bool isAvailable;
  final String? errorMessage;

  bool get isHighContrastRequired => level == LightLevel.high;

  LightSensorState copyWith({
    int? lux,
    LightLevel? level,
    bool? isAvailable,
    String? errorMessage,
  }) {
    return LightSensorState(
      lux: lux ?? this.lux,
      level: level ?? this.level,
      isAvailable: isAvailable ?? this.isAvailable,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}

/// Service de gestion du capteur de luminosité ambiante avec fallback gracieux.
abstract class LightSensorService {
  Stream<LightSensorState> watch();
  Future<LightSensorState> getCurrentState();
  void dispose();
}

class LightSensorServiceImpl implements LightSensorService {
  LightSensorServiceImpl({Stream<int>? sensorStream}) : _sensorStream = sensorStream;

  final Stream<int>? _sensorStream;
  StreamSubscription<int>? _subscription;
  final _controller = StreamController<LightSensorState>.broadcast();

  static LightLevel levelFromLux(int lux) {
    if (lux < 50) return LightLevel.low;
    if (lux > 5000) return LightLevel.high;
    return LightLevel.normal;
  }

  @override
  Stream<LightSensorState> watch() {
    if (_subscription != null) return _controller.stream;

    try {
      final stream = _sensorStream;
      if (stream != null) {
        _subscription = stream.listen(
          (lux) {
            final state = LightSensorState(
              lux: lux,
              level: levelFromLux(lux),
              isAvailable: true,
            );
            _controller.add(state);
          },
          onError: (Object error) {
            _controller.add(
              LightSensorState(
                lux: 300,
                level: LightLevel.normal,
                isAvailable: false,
                errorMessage: error.toString(),
              ),
            );
          },
        );
      } else {
        _controller.add(const LightSensorState.fallback());
      }
    } catch (e) {
      _controller.add(const LightSensorState.fallback());
    }

    return _controller.stream;
  }

  @override
  Future<LightSensorState> getCurrentState() async {
    try {
      final stream = watch();
      return await stream.first.timeout(
        const Duration(milliseconds: 500),
        onTimeout: () => const LightSensorState.fallback(),
      );
    } catch (_) {
      return const LightSensorState.fallback();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _controller.close();
  }
}
