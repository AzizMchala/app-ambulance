import 'dart:async';
import 'service_cards.dart';
import 'voice_interview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import 'fleet_answers.dart';
import 'fleet_visuals.dart';
import 'repository.dart';

final chatAudio = Provider.autoDispose<InterviewAudio>((ref) => FrenchAudio());

class FleetHelp extends StatelessWidget {
  const FleetHelp({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motion(context, 480),
    curve: Curves.easeOutBack,
    tween: Tween(begin: 0, end: 1),
    builder: (_, v, child) => Transform.scale(scale: v, child: child),
    child: FloatingActionButton.small(
      heroTag: null,
      tooltip: 'Aide sur la flotte',
      backgroundColor: const Color(0xff222222),
      foregroundColor: const Color(0xffffc7b8),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 530),
        backgroundColor: context.colors.surface,
        clipBehavior: Clip.antiAlias,
        builder: (_) => const _Conversation(),
      ),
      child: const Icon(Icons.question_mark_rounded, size: 20),
    ),
  );
}

class _Conversation extends ConsumerStatefulWidget {
  const _Conversation();
  @override
  ConsumerState<_Conversation> createState() => _ChatState();
}

class _ChatState extends ConsumerState<_Conversation>
    with WidgetsBindingObserver {
  final input = TextEditingController();
  final scroll = ScrollController();
  final history = <(bool, String)>[(false, helpText)];
  bool busy = false;
  InterviewAudio? audio;
  bool listening = false, consent = false;
  int turn = 0;
  int? reading;
  String? notice;
  String draft = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(silence());
    }
  }

  Future<void> silence() async {
    turn++;
    if (listening) input.text = draft;
    setState(() {
      listening = false;
      reading = null;
      notice = null;
    });
    await audio?.stop();
  }

  Future<void> play(int index) async {
    if (reading == index) return silence();
    if (reading != null) await silence();
    if (!mounted || listening || busy) return;
    final id = ++turn;
    setState(() {
      reading = index;
      notice = null;
    });
    try {
      final text = history[index].$2
          .replaceAll(' · ', ', ')
          .replaceAll('#', 'numéro ');
      for (final line in text.split('\n')) {
        if (!mounted || id != turn) return;
        await audio!.speak(line);
      }
    } catch (_) {
      if (mounted && id == turn) {
        notice =
            'Lecture indisponible. Vérifiez la voix française de votre appareil.';
        await audio?.stop();
      }
    } finally {
      if (mounted && id == turn) setState(() => reading = null);
    }
  }

  Future<void> dictate() async {
    if (listening) return silence();
    FocusScope.of(context).unfocus();
    if (reading != null) await silence();
    if (!mounted || busy) return;
    if (!consent) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Question vocale'),
          content: const Text(
            'Parlez en français après activation du micro. Votre question sera envoyée automatiquement à l’assistant et la réponse sera lue à voix haute. Le service vocal de votre appareil peut traiter la voix en ligne.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.mic),
              label: const Text('Parler'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
      consent = true;
    }
    final id = ++turn;
    draft = input.text;
    input.clear();
    setState(() {
      listening = true;
      notice = null;
    });
    try {
      final question = (await audio!.hear((text) {
        if (mounted && id == turn) input.text = text;
      })).trim();
      if (!mounted || id != turn) return;
      if (question.isEmpty) {
        throw StateError('Aucune question entendue. Réessayez.');
      }
      setState(() => listening = false);
      input.text = draft;
      if (question.length > 180) {
        setState(() => notice = 'Posez une question plus courte.');
        return;
      }
      await ask(question, vocal: true);
    } catch (e) {
      if (!mounted || id != turn) return;
      input.text = draft;
      setState(() {
        listening = false;
        notice = e is StateError
            ? e.message
            : 'Micro indisponible. Vous pouvez écrire votre question.';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    turn++;
    if (reading != null || listening) unawaited(audio?.stop());
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void append(bool user, String msg) {
    setState(() {
      history.add((user, msg));
      busy = user;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> ask(String question, {bool vocal = false}) async {
    final text = question.trim();
    if (busy || listening || text.isEmpty) return;
    if (reading != null) await silence();
    if (!mounted) return;
    final id = ++turn;
    notice = null;
    if (!vocal) input.clear();
    append(true, text);
    try {
      final data = await ref.read(fleetRepository).read();
      if (mounted) append(false, fleetAnswer(text, data));
    } catch (_) {
      if (mounted) {
        append(
          false,
          'Impossible de vérifier la flotte. Vérifiez la connexion et réessayez.',
        );
      }
    }
    if (mounted && vocal && id == turn) await play(history.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    audio = ref.watch(chatAudio);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child: Column(
            children: [
              Container(
                color: const Color(0xff222222),
                padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xffffc7b8),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Aide sur la flotte',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'IA locale · Consultation uniquement',
                            style: TextStyle(
                              color: Color(0xffffd9cf),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fermer',
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scroll,
                  padding: const EdgeInsets.all(14),
                  itemCount: history.length,
                  itemBuilder: (_, i) {
                    final (me, msg) = history[i];
                    return FleetReveal(
                      Align(
                        alignment: me
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: .91,
                          child: Container(
                            padding: const EdgeInsets.all(13),
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: me ? c.action : c.actionTint,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  msg,
                                  textDirection: RegExp(r'^[ء-ي]').hasMatch(msg)
                                      ? TextDirection.rtl
                                      : TextDirection.ltr,
                                  style: TextStyle(
                                    color: me ? c.onAction : c.onActionTint,
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                ),
                                if (!me && i > 0)
                                  TextButton.icon(
                                    onPressed: busy || listening
                                        ? null
                                        : () => play(i),
                                    icon: Icon(
                                      reading == i
                                          ? Icons.stop_circle_outlined
                                          : Icons.volume_up_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      reading == i
                                          ? 'Arrêter la lecture'
                                          : 'Écouter',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (busy || listening)
                const LinearProgressIndicator(minHeight: 2),
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    notice!,
                    style: TextStyle(color: c.danger, fontSize: 12),
                  ),
                ),
              SizedBox(
                height: 46,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final q in [
                      'Disponibles',
                      'En mission',
                      'Maintenance',
                      'Hors service',
                      'Sans couverture',
                      'Bilan',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(q),
                          onPressed: busy || listening ? null : () => ask(q),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        readOnly: listening,
                        controller: input,
                        maxLength: 180,
                        decoration: InputDecoration(
                          hintText: listening
                              ? 'Je vous écoute…'
                              : 'Votre question…',
                          counterText: '',
                          isDense: true,
                        ),
                        textInputAction: TextInputAction.send,
                        onSubmitted: ask,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton.filledTonal(
                      tooltip: listening
                          ? 'Annuler la dictée'
                          : 'Poser une question en français',
                      onPressed: busy ? null : dictate,
                      icon: Icon(
                        listening ? Icons.stop_rounded : Icons.mic_rounded,
                        color: listening ? c.danger : c.action,
                      ),
                    ),
                    IconButton.filled(
                      tooltip: 'Envoyer',
                      onPressed: busy || listening
                          ? null
                          : () => ask(input.text),
                      icon: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
