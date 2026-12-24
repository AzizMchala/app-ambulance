import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:light/light.dart';

import '../../../../core/services/light_sensor_service.dart';

final lightSensorServiceProvider = Provider<LightSensorService>((ref) {
  Stream<int>? sensorStream;
  try {
    sensorStream = Light().lightSensorStream;
  } catch (_) {
    sensorStream = null;
  }

  final service = LightSensorServiceImpl(sensorStream: sensorStream);
  ref.onDispose(service.dispose);
  return service;
});

final lightSensorStateProvider = StreamProvider<LightSensorState>((ref) {
  final service = ref.watch(lightSensorServiceProvider);
  return service.watch();
});
