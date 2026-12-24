import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/errors/app_failure.dart';
import '../core/errors/failure_messages.dart';
import '../core/theme/widgets.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/auth/presentation/session_controller.dart';
import '../l10n/app_localizations.dart';
import 'home_screen.dart';

class RappelsApp extends ConsumerWidget {
  const RappelsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'NAJD E5 Rappels',
      debugShowCheckedModeBanner: false,
      themeMode: ref.watch(themeModeProvider),
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      locale: const Locale('fr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const _SessionGate(),
    );
  }
}

/// Affiche la connexion ou les rappels selon la session.
class _SessionGate extends ConsumerWidget {
  const _SessionGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(sessionControllerProvider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const Scaffold(body: LoadingView()),
          error: (error, _) => Scaffold(
            body: ErrorView(
              message: failureMessage(
                AppLocalizations.of(context),
                error is AppFailure ? error : UnexpectedFailure(error),
              ),
              onRetry: () => ref.invalidate(sessionControllerProvider),
            ),
          ),
          data: (user) => user == null ? const AuthScreen() : HomeScreen(user: user),
        );
  }
}
