import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../session_controller.dart';

/// Carte permettant d'activer ou de désactiver la connexion par reconnaissance faciale.
class BiometricSecurityCard extends ConsumerStatefulWidget {
  const BiometricSecurityCard({super.key});

  @override
  ConsumerState<BiometricSecurityCard> createState() => _BiometricSecurityCardState();
}

class _BiometricSecurityCardState extends ConsumerState<BiometricSecurityCard> {
  bool _busy = false;

  Future<void> _toggle(bool enable) async {
    if (_busy) return;
    NajdHaptics.loginTap();
    setState(() => _busy = true);
    try {
      if (enable) {
        final ok = await ref.read(sessionControllerProvider.notifier).enableBiometricLogin();
        if (mounted && ok) {
          AppFeedback.toast(context, 'Reconnaissance faciale activée sur cet appareil.');
        }
      } else {
        await ref.read(sessionControllerProvider.notifier).disableBiometricLogin();
        if (mounted) {
          AppFeedback.toast(context, 'Reconnaissance faciale désactivée.');
        }
      }
    } on AppFailure catch (f) {
      if (mounted) {
        AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), f), error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final statusAsync = ref.watch(biometricStatusProvider);
    final status = statusAsync.value;
    final isEnrolled = status?.isEnrolled ?? false;
    final supported = status?.deviceSupported ?? false;
    final hasFace = status?.hasFace ?? false;

    final subtitle = !supported
        ? 'Biométrie non disponible sur cet appareil.'
        : isEnrolled
            ? 'Activée pour ${status!.enrolledAccount!.fullName}. Connexion rapide par visage prête.'
            : hasFace
                ? 'Déverrouillez votre compte NAJD\'ALERTE par reconnaissance faciale.'
                : 'Activez l\'accès rapide biométrique (visage / empreinte Android).';

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isEnrolled ? c.actionTint : c.surfaceSunken,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              Icons.face_rounded,
              color: isEnrolled ? c.action : c.inkSoft,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reconnaissance faciale',
                  style: context.text.titleSmall!.copyWith(color: c.ink),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: context.text.bodySmall!.copyWith(color: c.inkSoft)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: isEnrolled,
            activeTrackColor: c.action,
            onChanged: (_busy || !supported) ? null : _toggle,
          ),
        ],
      ),
    );
  }
}
