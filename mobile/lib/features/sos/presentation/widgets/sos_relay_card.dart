import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../controllers/sos_relay_controller.dart';
import '../sos_paths.dart';

/// État réel de l'envoi à l'hôpital, affiché dans la fiche d'alerte.
/// « Reçue » n'apparaît qu'après la réponse du serveur.
class SosRelayCard extends ConsumerStatefulWidget {
  const SosRelayCard({super.key});

  @override
  ConsumerState<SosRelayCard> createState() => _SosRelayCardState();
}

class _SosRelayCardState extends ConsumerState<SosRelayCard> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // L'application SMS passe devant dès le déclenchement et peut couper le GPS : on reprend au retour.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (ref.read(sosRelayControllerProvider) is RelayFailed) {
          ref.read(sosRelayControllerProvider.notifier).retry();
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _open(String path) {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    router.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final controller = ref.read(sosRelayControllerProvider.notifier);
    final state = ref.watch(sosRelayControllerProvider);

    Widget action(String label, VoidCallback onPressed) => AppButton(
      label: label,
      compact: true,
      expand: false,
      variant: AppButtonVariant.secondary,
      onPressed: onPressed,
    );

    return Semantics(
      liveRegion: true,
      child: AnimatedSwitcher(
        duration: AppMotion.normal,
        child: KeyedSubtree(
          key: ValueKey(state.runtimeType),
          child: switch (state) {
            RelayIdle() || RelayLocating() => const _Progress('Recherche de votre position…'),
            RelaySending() => const _Progress('Envoi à l’hôpital…'),
            RelayReceived(:final request) => InlineNotice(
              tone: NoticeTone.success,
              title: 'Alerte reçue par l’hôpital',
              message: 'Votre position a été transmise à ${Formatters.time(request.createdAt)}.',
              action: action('Suivre ma demande', () => _open(SosPaths.detail(request.id))),
            ),
            RelayStalePosition(:final reading) => InlineNotice(
              tone: NoticeTone.warning,
              title: 'L’hôpital n’est pas encore prévenu',
              message: 'Le GPS ne répond pas. Dernière position connue : ${Formatters.relative(l, reading.fix.capturedAt)}.',
              action: Wrap(
                spacing: AppSpace.x2,
                runSpacing: AppSpace.x2,
                children: [
                  action('Envoyer cette position', () => controller.sendStale(reading)),
                  action('Saisir mon adresse', () => _open(SosPaths.review)),
                ],
              ),
            ),
            RelayFailed(:final failure) => InlineNotice(
              tone: NoticeTone.danger,
              title: 'L’hôpital n’est pas prévenu',
              message: '${failureMessage(l, failure)} Appelez le 190 si l’urgence est vitale.',
              action: Wrap(
                spacing: AppSpace.x2,
                runSpacing: AppSpace.x2,
                children: [
                  action('Réessayer', controller.retry),
                  if (failure is! NetworkFailure) action('Saisir mon adresse', () => _open(SosPaths.review)),
                ],
              ),
            ),
          },
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: context.colors.action)),
      const SizedBox(width: AppSpace.x3),
      Expanded(child: Text(label, style: context.text.titleMedium)),
    ],
  );
}
