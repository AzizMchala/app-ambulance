import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/core/services/light_sensor_service.dart';

void main() {
  group('LightSensorService', () {
    test('calcul des niveaux de luminosité', () {
      expect(LightSensorServiceImpl.levelFromLux(10), LightLevel.low);
      expect(LightSensorServiceImpl.levelFromLux(500), LightLevel.normal);
      expect(LightSensorServiceImpl.levelFromLux(8000), LightLevel.high);
    });

    test('reçoit les valeurs de lux depuis un flux', () async {
      final controller = StreamController<int>();
      final service = LightSensorServiceImpl(sensorStream: controller.stream);

      final events = <LightSensorState>[];
      service.watch().listen(events.add);

      controller.add(20);
      controller.add(6000);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(events.length, 2);
      expect(events[0].level, LightLevel.low);
      expect(events[1].level, LightLevel.high);
      expect(events[1].isHighContrastRequired, isTrue);

      service.dispose();
      await controller.close();
    });

    test('mode fallback quand le capteur n\'est pas fourni', () async {
      final service = LightSensorServiceImpl(sensorStream: null);
      final state = await service.getCurrentState();

      expect(state.isAvailable, isFalse);
      expect(state.level, LightLevel.normal);
      expect(state.lux, 300);
      service.dispose();
    });
  });
}
