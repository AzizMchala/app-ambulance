import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/failure_messages.dart';
import '../../../core/theme/widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../../reminders/presentation/controllers/reminders_controller.dart';
import 'session_controller.dart';

class AccountMenuButton extends ConsumerWidget {
  const AccountMenuButton({super.key});

  Future<void> _toggleBiometric(BuildContext context, WidgetRef ref, bool currentlyEnrolled) async {
    try {
      if (currentlyEnrolled) {
        await ref.read(sessionControllerProvider.notifier).disableBiometricLogin();
        if (context.mounted) {
          AppFeedback.toast(context, 'Reconnaissance faciale désactivée.');
        }
      } else {
        final ok = await ref.read(sessionControllerProvider.notifier).enableBiometricLogin();
        if (context.mounted && ok) {
          AppFeedback.toast(context, 'Reconnaissance faciale activée sur cet appareil.');
        }
      }
    } on AppFailure catch (f) {
      if (context.mounted) {
        AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), f), error: true);
      }
    }
  }

  Future<void> _logout(WidgetRef ref) async {
    final session = ref.read(sessionControllerProvider.notifier);
    // Les rappels du patient ne doivent pas sonner après sa déconnexion.
    if (ref.read(sessionControllerProvider).value?.isPatient ?? false) {
      await ref.read(remindersControllerProvider.notifier).stopNotifications();
    }
    await session.logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bioStatus = ref.watch(biometricStatusProvider).value;
    final isBioEnrolled = bioStatus?.isEnrolled ?? false;

    return PopupMenuButton<String>(
      tooltip: l.authLogout,
      icon: Icon(Icons.account_circle_outlined, color: context.colors.ink, size: 28),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
      onSelected: (value) {
        if (value == 'theme') {
          ref.read(themeModeProvider.notifier).toggle();
        } else if (value == 'biometric') {
          _toggleBiometric(context, ref, isBioEnrolled);
        } else if (value == 'logout') {
          _logout(ref);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem<String>(
          value: 'biometric',
          child: Row(
            children: [
              Icon(
                Icons.face_rounded,
                size: 20,
                color: isBioEnrolled ? context.colors.action : null,
              ),
              const SizedBox(width: AppSpace.x3),
              Text(isBioEnrolled ? 'Désactiver reconn. faciale' : 'Activer reconn. faciale'),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'theme',
          child: Row(
            children: [
              Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 20),
              const SizedBox(width: AppSpace.x3),
              Text(isDark ? 'Mode clair' : 'Mode sombre'),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              const Icon(Icons.logout_rounded, size: 20),
              const SizedBox(width: AppSpace.x3),
              Text(l.authLogout),
            ],
          ),
        ),
      ],
    );
  }
}
