import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'ambulance_image.dart';
import 'regions.dart';
import 'repository.dart';
import 'fleet_visuals.dart';

const questions = {
  'bodyStyle':
      'Quel type de véhicule ? Fourgon, berline, quatre-quatre ou pick-up ?',
  'label': 'Quel nom souhaitez-vous donner à cette ambulance ?',
  'registration':
      'Quelle est son immatriculation ? Dites les lettres et les chiffres un par un.',
  'governorate': 'Dans quel gouvernorat sera-t-elle basée ?',
  'vehicleType':
      'Quel niveau de médicalisation ? Standard, médicalisée ou soins intensifs ?',
};

String _words(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[èéêë]'), 'e')
    .replaceAll(RegExp('[àâ]'), 'a')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
    .trim();

String? voiceValue(String key, String answer) {
  final raw = answer.trim().replaceFirst(RegExp(r'[.,!?]+$'), '').trim();
  if (raw.isEmpty) return null;
  final text = _words(raw);
  if (key == 'label') {
    final name = raw.replaceFirst(
      RegExp(
        "^(elle s'appelle|le nom est|je veux l'appeler) +",
        caseSensitive: false,
      ),
      '',
    );
    return name.length <= 60 ? name : null;
  }
  if (key == 'registration') {
    const digits = {
      'zero': '0',
      'un': '1',
      'une': '1',
      'deux': '2',
      'trois': '3',
      'quatre': '4',
      'cinq': '5',
      'six': '6',
      'sept': '7',
      'huit': '8',
      'neuf': '9',
      'tiret': '-',
    };
    final plate = raw
        .toLowerCase()
        .replaceAll(RegExp(r"^(la plaque est|l'immatriculation est) +"), '')
        .split(RegExp(r'[ ,]+'))
        .map((w) => digits[_words(w)] ?? w)
        .join()
        .toUpperCase();
    return plate.isNotEmpty && plate.length <= 20 ? plate : null;
  }
  final options = switch (key) {
    'bodyStyle' => {
      'VAN': ['fourgon', 'fourgonette', 'fourgonnette', 'van'],
      'SEDAN': ['berline', 'voiture'],
      'SUV': [
        'suv',
        's u v',
        '4 4',
        '4x4',
        '4 x 4',
        'quatre quatre',
        'quatre fois quatre',
      ],
      'PICKUP': ['pick up', 'pickup', 'pic up'],
    },
    'vehicleType' => {
      'BASIC': ['standard', 'simple', 'basique'],
      'MEDICALIZED': ['medicalisee', 'medicalise'],
      'INTENSIVE_CARE': ['soins intensifs', 'intensif', 'reanimation'],
    },
    'governorate' => {
      for (final name in governorates)
        name: [
          _words(name),
          if (name == 'Le Kef') 'kef',
          if (name == 'Bizerte') 'bizerte',
          if (name == 'Jendouba') 'jandouba',
          if (name == 'Kébili') 'kebilli',
        ],
    },
    _ => <String, List<String>>{},
  };
  final matches = options.entries
      .where((e) => e.value.any((v) => ' $text '.contains(' $v ')))
      .toList();
  return matches.length == 1 ? matches.single.key : null;
}

abstract interface class InterviewAudio {
  Future<void> speak(String message);
  Future<String> hear(ValueChanged<String> partial);
  Future<void> stop();
}

class FrenchAudio implements InterviewAudio {
  final _speech = SpeechToText();
  final _tts = FlutterTts();
  Completer<String>? pending;
  int generation = 0;

  @override
  Future<void> speak(String message) async {
    final id = generation;
    await _tts.setLanguage('fr-FR');
    await _tts.awaitSpeakCompletion(true);
    if (id != generation) return;
    final result = await _tts
        .speak(message)
        .timeout(const Duration(seconds: 18));
    if (result == 0) throw StateError('Voix française indisponible.');
  }

  @override
  Future<String> hear(ValueChanged<String> partial) async {
    final id = generation;
    final enabled = await _speech.initialize(
      options: [SpeechToText.androidNoBluetooth, SpeechToText.iosNoBluetooth],
    );
    if (id != generation) return '';
    if (!enabled) {
      throw StateError(
        'Autorisez le micro et la reconnaissance vocale sur cet appareil.',
      );
    }
    final done = pending = Completer<String>();
    _speech.errorListener = (e) {
      if (!done.isCompleted) {
        done.completeError(
          StateError(
            e.errorMsg.contains('permission')
                ? 'Autorisez le micro pour répondre.'
                : 'Réponse non reconnue. Vérifiez le micro et réessayez.',
          ),
        );
      }
    };
    try {
      final response = done.future.timeout(
        const Duration(seconds: 18),
        onTimeout: () => '',
      );
      unawaited(
        _speech
            .listen(
              listenOptions: SpeechListenOptions(
                localeId: 'fr-FR',
                listenFor: const Duration(seconds: 14),
                pauseFor: const Duration(seconds: 3),
                cancelOnError: true,
                partialResults: true,
              ),
              onResult: (r) {
                if (done.isCompleted || generation != id) return;
                partial(r.recognizedWords);
                if (r.finalResult) done.complete(r.recognizedWords);
              },
            )
            .then<void>(
              (_) {},
              onError: (Object e) {
                if (!done.isCompleted) done.completeError(e);
              },
            ),
      );
      return await response;
    } finally {
      if (generation == id) {
        pending = null;
        _speech.errorListener = null;
        await _speech.cancel();
      }
    }
  }

  @override
  Future<void> stop() async {
    generation++;
    final c = pending;
    if (c != null && !c.isCompleted) c.complete('');
    pending = null;
    _speech.errorListener = null;
    try {
      await _tts.stop();
    } catch (_) {}
    try {
      await _speech.cancel();
    } catch (_) {}
  }
}

class VoiceInterview extends StatefulWidget {
  const VoiceInterview({super.key, this.audio});
  final InterviewAudio? audio;
  @override
  State<VoiceInterview> createState() => _VoiceState();
}

class _VoiceState extends State<VoiceInterview> with WidgetsBindingObserver {
  late final audio = widget.audio ?? FrenchAudio();
  final Item answers = {};
  int turn = 0;
  bool active = false, listening = false;
  String heard = '', message = '';
  bool get complete => answers.length == questions.length;
  String get current => questions.keys.elementAt(answers.length);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    turn++;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(audio.stop());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      pause();
    }
  }

  void pause() {
    turn++;
    unawaited(audio.stop());
    setState(() {
      active = false;
      listening = false;
      message = 'En pause. Vous pouvez reprendre la dictée.';
    });
  }

  Future<void> start() async {
    final id = ++turn;
    bool valid() => mounted && turn == id;
    try {
      while (valid() && !complete) {
        final key = current;
        setState(() {
          active = true;
          listening = false;
          message = '';
          heard = '';
        });
        await audio.speak(questions[key]!);
        if (!valid()) return;
        setState(() => listening = true);
        final result = await audio.hear((s) {
          if (valid()) setState(() => heard = s);
        });
        if (!valid()) return;
        final value = voiceValue(key, result);
        if (value == null) {
          throw StateError(
            'Réponse non reconnue. Répétez une seule réponse ou passez au formulaire.',
          );
        }
        setState(() {
          answers[key] = value;
          listening = false;
          heard = '';
        });
      }
      if (valid()) {
        setState(() => active = false);
        await audio.speak(
          'Merci. Vérifiez vos réponses, surtout la plaque, avant d’enregistrer.',
        );
      }
    } catch (e) {
      if (valid()) {
        setState(() {
          active = false;
          listening = false;
          message = e is StateError
              ? e.message
              : 'Service vocal indisponible. Réessayez ou utilisez le formulaire.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      title: const Text('Assistant vocal'),
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            FleetBanner(
              animate: false,
              child: Column(
                children: [
                  Icon(
                    complete
                        ? Icons.check_circle_outline
                        : listening
                        ? Icons.mic_rounded
                        : Icons.record_voice_over_outlined,
                    color: const Color(0xff93f2da),
                    size: 36,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    complete
                        ? 'Vérifiez vos réponses'
                        : "Question ${answers.length + 1}/5 · ${listening
                              ? 'À vous de parler'
                              : active
                              ? 'Écoutez'
                              : 'Français'}",
                    style: const TextStyle(
                      color: Color(0xff93f2da),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    complete
                        ? 'Vous pourrez encore modifier la fiche avant de l’enregistrer.'
                        : questions[current]!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
            if (listening) const LinearProgressIndicator(),
            if (heard.isNotEmpty) Text(heard),
            if (answers.isEmpty && !active)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Répondez après chaque question. Le service vocal de votre appareil peut traiter votre voix en ligne.',
                ),
              ),
            for (final entry in answers.entries)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.check_circle_outline,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(
                  bodyStyles[entry.value] ??
                      (entry.key == 'vehicleType'
                          ? states[entry.value]
                          : null) ??
                      entry.value.toString(),
                ),
                trailing: !active && entry.key == answers.keys.last
                    ? IconButton(
                        tooltip: 'Redire la dernière réponse',
                        icon: const Icon(Icons.undo),
                        onPressed: () {
                          unawaited(audio.stop());
                          setState(() {
                            answers.remove(entry.key);
                            message = '';
                          });
                        },
                      )
                    : null,
              ),
            if (message.isNotEmpty)
              Text(message, style: TextStyle(color: color.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, answers),
          child: Text(complete ? 'Vérifier la fiche' : 'Saisie manuelle'),
        ),
        if (!complete)
          FilledButton.icon(
            onPressed: active ? pause : start,
            icon: Icon(active ? Icons.pause : Icons.mic),
            label: Text(
              active
                  ? 'Pause'
                  : message.isEmpty
                  ? 'Commencer'
                  : 'Reprendre',
            ),
          ),
      ],
    );
  }
}
