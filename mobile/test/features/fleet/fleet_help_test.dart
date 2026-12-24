import 'dart:async';
import 'package:flutter/material.dart';
import 'package:urgences_medicales/features/ambulance_fleet/voice_interview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_answers.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_help.dart';
import 'package:urgences_medicales/features/ambulance_fleet/repository.dart';
import 'package:urgences_medicales/fleet_demo.dart' show MemoryFleet;

class ChatTestAudio implements InterviewAudio {
  final spoken = <String>[];
  Completer<String>? reply;
  @override
  Future<String> hear(ValueChanged<String> partial) {
    partial('Combien');
    reply = Completer<String>();
    return reply!.future;
  }

  @override
  Future<void> speak(String message) async {
    spoken.add(message);
  }

  @override
  Future<void> stop() async {
    if (reply != null && !reply!.isCompleted) reply!.complete('Annulé');
  }
}

void main() {
  testWidgets('Annuler la dictée, demander puis réécouter en français', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final audio = ChatTestAudio();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fleetRepository.overrideWithValue(MemoryFleet()),
          chatAudio.overrideWithValue(audio),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(floatingActionButton: FleetHelp()),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byType(FloatingActionButton));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Brouillon');
    final mic = find.byTooltip('Poser une question en français');
    await t.tap(mic);
    await t.pumpAndSettle();
    expect(audio.reply, isNull);
    await t.tap(find.text('Parler'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.byTooltip('Annuler la dictée'));
    await t.pumpAndSettle();
    expect(find.text('Brouillon'), findsOneWidget);
    expect(audio.spoken, isEmpty);
    await t.tap(mic);
    await t.pump();
    audio.reply!.complete('Combien d’ambulances disponibles à Tunis ?');
    await t.pumpAndSettle();
    expect(audio.spoken.join(' '), contains('Unité Tunis'));
    final count = audio.spoken.length;
    await t.tap(find.text('Écouter'));
    await t.pumpAndSettle();
    expect(audio.spoken.length, 2 * count);
  });
  final Item data = {
    'dispatcher': true,
    'vehicles': <Item>[
      {
        'id': 1,
        'label': 'Car 1',
        'plate_number': 'TN-1',
        'governorate': 'Bizerte',
        'status': 'AVAILABLE',
        'paramedic_user_id': 1,
      },
      {
        'id': 2,
        'label': 'Car 2',
        'plate_number': 'TN-2',
        'governorate': 'Bizerte',
        'status': 'AVAILABLE',
      },
      {
        'id': 3,
        'label': 'omar',
        'plate_number': 'TN-3',
        'governorate': 'Jendouba',
        'status': 'ASSIGNED',
        'paramedic_user_id': 2,
      },
    ],
    'missions': <Item>[
      {
        'ambulance_id': 3,
        'active_flag': 1,
        'sos_request_id': 42,
        'status': 'EN_ROUTE',
      },
    ],
  };
  test('Local answers use staffed vehicles and current missions', () {
    for (final q in [
      'Fama ambulance fi Bizerte ?',
      'Combien de voitures disponibles à Bizerte ?',
      'فما اسعاف في بنزرت',
    ]) {
      expect(fleetAnswer(q, data), contains('TN-1'));
      expect(fleetAnswer(q, data), isNot(contains('TN-2')));
    }
    expect(fleetAnswer('En mission à Jendouba', data), contains('SOS · En route'));
    expect(fleetAnswer('Sans agent', data), contains('TN-2'));
    expect(fleetAnswer('omar', data), contains('En route'));
    expect(
      fleetAnswer('Envoyer ambulance', data),
      contains('Aucune ambulance envoyée'),
    );
    expect(fleetAnswer('Fama ambulance fi Marsa', data), contains('Précisez'));
    expect(fleetAnswer('météo', data), helpText);
  });
  testWidgets('Assistant sheet on phone', (t) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        overrides: [fleetRepository.overrideWithValue(MemoryFleet())],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const Scaffold(floatingActionButton: FleetHelp()),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byType(FloatingActionButton));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Fama ambulance fi Tunis ?');
    await t.tap(find.byTooltip('Envoyer'));
    await t.pumpAndSettle();
    expect(find.textContaining('Unité Tunis'), findsOneWidget);
  });
}
