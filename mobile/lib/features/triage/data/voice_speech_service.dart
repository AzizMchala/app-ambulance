import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Interface de reconnaissance vocale abstraite pour le triage d'urgence.
abstract class VoiceSpeechService {
  Future<bool> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  });

  Future<void> startListening({
    required void Function(String words, bool isFinal) onResult,
    void Function(double level)? onSoundLevel,
  });

  Future<void> stopListening();

  Future<void> cancel();
}

/// Implémentation réelle utilisant le microphone de l'appareil (`speech_to_text`).
class DeviceVoiceSpeechService implements VoiceSpeechService {
  DeviceVoiceSpeechService([SpeechToText? speech]) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _initialized = false;
  String _preferredLocaleId = 'fr_FR';

  void Function(String status)? _onStatus;
  void Function(String error)? _onError;

  @override
  Future<bool> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    // Met toujours à jour les callbacks vers l'écran actif (évite les listeners périmés).
    _onStatus = onStatus;
    _onError = onError;

    if (_initialized && _speech.isAvailable) {
      return true;
    }

    try {
      final available = await _speech.initialize(
        onStatus: (s) => _onStatus?.call(s),
        onError: (e) => _onError?.call(e.errorMsg),
        options: [SpeechToText.androidNoBluetooth],
      );
      if (available) {
        try {
          final locales = await _speech.locales().timeout(const Duration(seconds: 2));
          final french = locales.where((l) => l.localeId.toLowerCase().startsWith('fr')).toList();
          if (french.isNotEmpty) {
            _preferredLocaleId = french.first.localeId;
          }
        } catch (_) {
          // Garde fr_FR par défaut si la liste des langues tarde ou échoue.
        }
      }
      _initialized = available;
      return available;
    } catch (e) {
      debugPrint('Speech init error: $e');
      _onError?.call(e.toString());
      return false;
    }
  }

  @override
  Future<void> startListening({
    required void Function(String words, bool isFinal) onResult,
    void Function(double level)? onSoundLevel,
  }) async {
    if (_speech.isListening) {
      await _speech.cancel();
    }
    await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: _preferredLocaleId,
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
        pauseFor: const Duration(seconds: 4),
        listenFor: const Duration(seconds: 45),
      ),
      onSoundLevelChange: onSoundLevel,
      onResult: (result) => onResult(result.recognizedWords, result.finalResult),
    );
  }

  @override
  Future<void> stopListening() => _speech.stop();

  @override
  Future<void> cancel() => _speech.cancel();
}

final voiceSpeechServiceProvider = Provider<VoiceSpeechService>((ref) => DeviceVoiceSpeechService());
