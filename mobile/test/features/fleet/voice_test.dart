import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/ambulance_fleet/voice_interview.dart';

class ScriptAudio implements InterviewAudio {
  final prompts = <String>[];
  final replies = [
    'un vélo',
    'une berline',
    'Unité du nord',
    'T N tiret un deux trois',
    'à Bizerte',
    'médicalisée',
  ];
  @override
  Future<void> speak(String message) async {
    prompts.add(message);
  }

  @override
  Future<String> hear(ValueChanged<String> partial) async {
    final result = replies.removeAt(0);
    partial(result);
    return result;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  test('Reconnaissance des modèles, lieux et niveaux', () {
    expect(voiceValue('bodyStyle', 'un quatre-quatre'), 'SUV');
    expect(voiceValue('bodyStyle', '4×4'), 'SUV');
    expect(voiceValue('bodyStyle', 'pick-up'), 'PICKUP');
    expect(voiceValue('bodyStyle', 'fourgon ou berline'), isNull);
    expect(
      voiceValue('governorate', 'Le gouvernorat de Sidi Bouzid'),
      'Sidi Bouzid',
    );
    expect(voiceValue('governorate', 'a Beja'), 'Béja');
    expect(voiceValue('vehicleType', 'soins intensifs'), 'INTENSIVE_CARE');
    expect(voiceValue('registration', 'T N zéro un 3'), 'TN013');
  });
  testWidgets('Interview en français, reprise et validation manuelle', (
    t,
  ) async {
    final audio = ScriptAudio();
    dynamic received;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                received = await showDialog<Map<String, dynamic>>(
                  context: ctx,
                  builder: (_) => VoiceInterview(audio: audio),
                );
              },
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    expect(audio.prompts, isEmpty);
    await t.tap(find.text('Commencer'));
    await t.pumpAndSettle();
    expect(find.textContaining('Réponse non reconnue'), findsOneWidget);
    await t.tap(find.text('Reprendre'));
    await t.pumpAndSettle();
    expect(audio.prompts.skip(1).take(5), questions.values);
    expect(received, isNull);
    await t.tap(find.text('Vérifier la fiche'));
    await t.pumpAndSettle();
    expect(received, {
      'bodyStyle': 'SEDAN',
      'label': 'Unité du nord',
      'registration': 'TN-123',
      'governorate': 'Bizerte',
      'vehicleType': 'MEDICALIZED',
    });
  });
}
