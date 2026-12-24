import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/widgets.dart';
import '../features/auth/domain/auth_user.dart';
import '../features/auth/presentation/session_controller.dart';
import '../features/reminders/presentation/controllers/reminders_controller.dart';
import '../features/reminders/presentation/widgets/medication_reminders_tab.dart';
import '../l10n/app_localizations.dart';

/// Coquille de l'application autonome autour de l'onglet E5.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.user});

  final AuthUser user;

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final confirmed = await AppFeedback.confirm(
      context,
      title: l.authLogoutTitle,
      body: 'Vos rappels ne sonneront plus sur ce téléphone jusqu\'à votre prochaine connexion.',
      confirmLabel: l.authLogoutConfirm,
      cancelLabel: l.commonCancel,
    );
    if (!confirmed) return;
    await ref.read(remindersControllerProvider.notifier).stopNotifications();
    await ref.read(sessionControllerProvider.notifier).logout();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.profileGreeting(user.firstName)),
        actions: [
          const ThemeToggleButton(),
          IconButton(
            tooltip: l.authLogout,
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: AppSpace.x2),
        ],
      ),
      body: const SafeArea(top: false, child: MedicationRemindersTab()),
    );
  }
}
