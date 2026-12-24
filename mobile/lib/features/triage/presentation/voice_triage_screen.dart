import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/brand/najd_haptics.dart';
import '../../../core/brand/najd_logo.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/errors/failure_messages.dart';
import '../../../core/theme/widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/triage_repository.dart';
import '../data/voice_speech_service.dart';
import '../domain/voice_triage_result.dart';

/// Écran de Triage Vocal IA en Temps Réel (« Parlez, l'IA alerte le SAMU »).
class VoiceTriageScreen extends ConsumerStatefulWidget {
  const VoiceTriageScreen({super.key});

  @override
  ConsumerState<VoiceTriageScreen> createState() => _VoiceTriageScreenState();
}

class _VoiceTriageScreenState extends ConsumerState<VoiceTriageScreen> with SingleTickerProviderStateMixin {
  static const _samplePhrase =
      'Mon père a une douleur dans la poitrine et respire mal, on est avenue Habib Bourguiba';

  final _transcriptController = TextEditingController();
  late final AnimationController _waveController;

  bool _listening = false;
  bool _analyzing = false;
  bool _dispatchedForSession = false;
  double _soundLevel = 0;
  String? _speechNotice;
  VoiceTriageResult? _result;

  String _humanizeSpeechError(String err) {
    final lower = err.toLowerCase();
    if (lower.contains('permission')) {
      return 'Permission microphone refusée. Activez le micro dans les paramètres Android.';
    }
    if (lower.contains('network')) {
      return 'Connexion Internet requise sur le téléphone pour la dictée vocale (ou saisissez le texte ci-dessous).';
    }
    if (lower.contains('no_match') || lower.contains('timeout')) {
      return 'Aucune parole comprise. Rapprochez-vous du micro et réessayez.';
    }
    if (lower.contains('busy')) {
      return 'Micro occupé, réinitialisé. Appuyez à nouveau pour parler.';
    }
    return 'Micro indisponible ($err). Saisissez ou utilisez un exemple ci-dessous.';
  }

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void dispose() {
    if (_listening) {
      unawaited(ref.read(voiceSpeechServiceProvider).cancel());
    }
    _waveController.dispose();
    _transcriptController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    NajdHaptics.loginTap();
    final speech = ref.read(voiceSpeechServiceProvider);

    if (_listening) {
      try {
        await speech.stopListening();
      } catch (_) {}
      if (!mounted) return;
      _waveController.stop();
      setState(() {
        _listening = false;
        _soundLevel = 0;
      });
      if (_transcriptController.text.trim().length >= 5 && !_dispatchedForSession && !_analyzing) {
        _dispatchedForSession = true;
        await _analyzeAndDispatch();
      }
      return;
    }

    setState(() {
      _speechNotice = null;
      _dispatchedForSession = false;
    });

    final bool available;
    try {
      available = await speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'done' || status == 'notListening' || status == 'doneNoResult') {
            _waveController.stop();
            setState(() {
              _listening = false;
              _soundLevel = 0;
            });
            if (status == 'done') {
              Future<void>.delayed(const Duration(milliseconds: 250), () {
                if (!mounted || _dispatchedForSession || _analyzing || _result != null) return;
                if (_transcriptController.text.trim().length >= 5) {
                  _dispatchedForSession = true;
                  unawaited(_analyzeAndDispatch());
                }
              });
            }
          }
        },
        onError: (err) {
          if (!mounted) return;
          _waveController.stop();
          if (err.toLowerCase().contains('busy')) {
            unawaited(speech.cancel());
          }
          setState(() {
            _listening = false;
            _soundLevel = 0;
            _speechNotice = _humanizeSpeechError(err);
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _speechNotice = _humanizeSpeechError(e.toString());
      });
      return;
    }

    if (!mounted) return;
    if (!available) {
      setState(() {
        _speechNotice = 'Reconnaissance vocale indisponible. Vous pouvez dicter au clavier ou tester l\'exemple.';
      });
      return;
    }

    setState(() {
      _listening = true;
      _result = null;
    });
    _waveController.repeat();

    try {
      await speech.startListening(
        onResult: (words, isFinal) {
          if (!mounted) return;
          setState(() {
            _transcriptController.text = words;
            _transcriptController.selection = TextSelection.fromPosition(
              TextPosition(offset: _transcriptController.text.length),
            );
          });
          if (isFinal && words.trim().length >= 5 && !_dispatchedForSession && !_analyzing) {
            _dispatchedForSession = true;
            _listening = false;
            _waveController.stop();
            unawaited(_analyzeAndDispatch());
          }
        },
        onSoundLevel: (level) {
          if (!mounted) return;
          setState(() => _soundLevel = level.clamp(0.0, 12.0));
        },
      );
    } catch (e) {
      if (!mounted) return;
      _waveController.stop();
      setState(() {
        _listening = false;
        _soundLevel = 0;
        _speechNotice = _humanizeSpeechError(e.toString());
      });
    }
  }

  Future<void> _useSampleAndAnalyze() async {
    NajdHaptics.loginTap();
    if (_listening) {
      await ref.read(voiceSpeechServiceProvider).stopListening();
      _waveController.stop();
    }
    setState(() {
      _listening = false;
      _speechNotice = null;
      _transcriptController.text = _samplePhrase;
    });
    await _analyzeAndDispatch();
  }

  Future<void> _analyzeAndDispatch() async {
    final text = _transcriptController.text.trim();
    if (text.length < 5) {
      setState(() {
        _speechNotice = 'Décrivez l\'urgence en quelques mots (ex. symptômes et lieu).';
      });
      return;
    }

    _dispatchedForSession = true;
    FocusScope.of(context).unfocus();
    setState(() {
      _analyzing = true;
      _speechNotice = null;
    });

    try {
      final results = await Future.wait<Object?>([
        ref.read(triageRepositoryProvider).analyzeVoiceEmergency(text),
        Future<void>.delayed(const Duration(milliseconds: 650)),
      ]);
      if (!mounted) return;
      final triage = results.first as VoiceTriageResult;
      ref.read(triageHistoryProvider.notifier).addResult(triage);

      if (triage.severity == TriageSeverity.p0Vital) {
        NajdHaptics.heartbeat();
      } else {
        NajdHaptics.loginTap();
      }
      setState(() {
        _analyzing = false;
        _result = triage;
      });
    } on AppFailure catch (f) {
      if (!mounted) return;
      setState(() {
        _analyzing = false;
        _speechNotice = failureMessage(AppLocalizations.of(context), f);
      });
    }
  }

  Future<void> _callSamu() async {
    NajdHaptics.heartbeat();
    final uri = Uri(scheme: 'tel', path: '190');
    final launched = await launchUrl(uri);
    if (!launched && mounted) {
      AppFeedback.toast(context, 'Composez le 190 (SAMU) — votre fiche IA est prête.');
    }
  }

  void _reset() {
    setState(() {
      _result = null;
      _speechNotice = null;
      _transcriptController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final topPadding = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: c.canvas,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.headerGradient(brightness),
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
            ),
            padding: EdgeInsets.only(
              top: topPadding + 10,
              left: 14,
              right: 20,
              bottom: 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.arrow_back_rounded, color: c.ink),
                      tooltip: 'Retour',
                    ),
                    const SizedBox(width: 4),
                    const Expanded(
                      child: NajdAlerteLogo(
                        variant: NajdLogoVariant.horizontal,
                        markSize: 28,
                        showTagline: false,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : NajdBrandColors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, size: 14, color: c.action),
                          const SizedBox(width: 4),
                          Text(
                            'IA SAMU',
                            style: TextStyle(
                              fontFamily: 'InstrumentSans',
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const ThemeToggleButton(onPeachHeader: true),
                  ],
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    'Triage Vocal IA',
                    style: TextStyle(
                      fontFamily: 'BricolageGrotesque',
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    "Parlez naturellement : l'IA extrait la gravité et alerte le SAMU.",
                    style: TextStyle(
                      fontFamily: 'InstrumentSans',
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: c.inkSoft,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ContentFrame(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  child: _analyzing
                      ? _buildAnalyzingCard(c)
                      : (_result != null ? _buildResultView(_result!, c) : _buildListeningView(c)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListeningView(AppColors c) {
    return Column(
      key: const ValueKey('voice-listening'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 20),
          decoration: BoxDecoration(
            color: c.surfaceSunken,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: _listening ? c.action.withValues(alpha: 0.45) : c.line,
              width: 1.4,
            ),
          ),
          child: Column(
            children: [
              GestureDetector(
                onTap: _toggleListening,
                child: SizedBox(
                  width: 156,
                  height: 156,
                  child: AnimatedBuilder(
                    animation: _waveController,
                    builder: (context, child) {
                      final pulse = _listening ? _waveController.value : 0.0;
                      final amp = _listening ? (1.0 + _soundLevel * 0.03) : 1.0;
                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          if (_listening) ...[
                            _WaveCircle(progress: pulse, maxSize: 154 * amp, color: c.action),
                            _WaveCircle(progress: (pulse + 0.5) % 1.0, maxSize: 154 * amp, color: c.action),
                          ] else
                            Container(
                              width: 122,
                              height: 122,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: c.action.withValues(alpha: 0.12),
                              ),
                            ),
                          Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [const Color(0xFFFF725B), c.action],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: c.action.withValues(alpha: 0.35),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Icon(
                              _listening ? Icons.stop_rounded : Icons.mic_rounded,
                              color: Colors.white,
                              size: 44,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _listening ? 'Écoute en cours... Appuyez pour analyser' : "Décrire l'urgence à la voix",
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'BricolageGrotesque',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: c.ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Symptômes, personne concernée et adresse exacte',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'InstrumentSans',
                  fontSize: 13,
                  color: c.inkMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        TextField(
          controller: _transcriptController,
          maxLines: 3,
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Transcription en direct',
            hintText: 'Ex : « Mon père a une douleur dans la poitrine et respire mal, on est avenue Habib Bourguiba »',
            alignLabelWithHint: true,
          ),
        ),

        if (_speechNotice != null) ...[
          const SizedBox(height: 12),
          InlineNotice(tone: NoticeTone.warning, message: _speechNotice!),
        ],

        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: _useSampleAndAnalyze,
          style: OutlinedButton.styleFrom(
            foregroundColor: c.action,
            backgroundColor: c.actionTint.withValues(alpha: 0.65),
            side: BorderSide(color: c.action.withValues(alpha: 0.35)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
          label: const Text(
            'Tester exemple : « Douleur poitrine, av. Habib Bourguiba »',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'InstrumentSans',
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        const SizedBox(height: 18),

        FilledButton.icon(
          onPressed: _analyzeAndDispatch,
          style: FilledButton.styleFrom(
            backgroundColor: c.action,
            foregroundColor: c.onAction,
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          icon: const Icon(Icons.send_rounded),
          label: const Text(
            'Analyser & Alerter le SAMU',
            style: TextStyle(
              fontFamily: 'InstrumentSans',
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAnalyzingCard(AppColors c) {
    return Container(
      key: const ValueKey('voice-analyzing'),
      padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 24),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 52,
            height: 52,
            child: CircularProgressIndicator(strokeWidth: 3.5, color: c.action),
          ),
          const SizedBox(height: 20),
          Text(
            'Analyse clinique IA en cours...',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'BricolageGrotesque',
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: c.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Extraction des symptômes, gravité et génération de la fiche médecin SAMU.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'InstrumentSans',
              fontSize: 13.5,
              color: c.inkMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultView(VoiceTriageResult r, AppColors c) {
    final (badgeBg, badgeFg) = switch (r.severity) {
      TriageSeverity.p0Vital => (c.action, Colors.white),
      TriageSeverity.p1Urgent => (const Color(0xFFD97706), Colors.white),
      TriageSeverity.p2Moderate => (c.success, Colors.white),
    };

    return Column(
      key: const ValueKey('voice-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.successTint,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.success.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: c.success, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.isOfflineFallback
                          ? 'Fiche clinique prête (mode local)'
                          : 'Fiche transmise au régulateur SAMU',
                      style: TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: c.success,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${r.dispatchUnit} • Arrivée estimée ~${r.etaMinutes} min',
                      style: TextStyle(
                        fontFamily: 'InstrumentSans',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: c.ink,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: badgeBg, borderRadius: BorderRadius.circular(999)),
                child: Text(
                  r.severityLabel,
                  style: TextStyle(
                    fontFamily: 'BricolageGrotesque',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        const SectionLabel('Zéro panique — Consignes immédiates'),
        ...List.generate(math.min(3, r.immediateInstructions.length), (index) {
          final text = r.immediateInstructions[index];
          final icon = switch (index) {
            0 => Icons.airport_shuttle_rounded,
            1 => Icons.favorite_rounded,
            _ => Icons.no_drinks_rounded,
          };
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: c.actionTint,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.action.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: c.action, shape: BoxShape.circle),
                    child: Icon(icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      text,
                      style: TextStyle(
                        fontFamily: 'BricolageGrotesque',
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),

        const SizedBox(height: 10),

        const SectionLabel('Résumé médecin prêt à lire'),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.surfaceSunken,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: r.symptoms
                    .map(
                      (s) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: c.action.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          s,
                          style: TextStyle(
                            fontFamily: 'InstrumentSans',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.action,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 14),
              InfoRow(label: 'Patient / Âge estimé', value: r.estimatedAge),
              InfoRow(label: 'Localisation', value: r.location),
              InfoRow(label: 'Moyen requis', value: r.dispatchUnit, valueColor: c.action),
              const Divider(height: 20),
              SelectableText(
                r.regulatorBrief,
                style: TextStyle(
                  fontFamily: 'InstrumentSans',
                  fontSize: 13.5,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        FilledButton.icon(
          onPressed: _callSamu,
          style: FilledButton.styleFrom(
            backgroundColor: c.action,
            foregroundColor: c.onAction,
            minimumSize: const Size(double.infinity, 56),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          ),
          icon: const Icon(Icons.phone_forwarded_rounded),
          label: const Text(
            'Appeler le 190 (SAMU) — Fiche envoyée',
            style: TextStyle(
              fontFamily: 'InstrumentSans',
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),

        const SizedBox(height: 10),

        AppButton(
          label: 'Nouvelle dictée vocale',
          variant: AppButtonVariant.secondary,
          icon: Icons.mic_none_rounded,
          onPressed: _reset,
        ),
      ],
    );
  }
}

class _WaveCircle extends StatelessWidget {
  const _WaveCircle({required this.progress, required this.maxSize, required this.color});

  final double progress;
  final double maxSize;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final size = 96 + (maxSize - 96) * progress;
    final opacity = (1 - progress).clamp(0.0, 1.0) * 0.35;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: opacity),
      ),
    );
  }
}
