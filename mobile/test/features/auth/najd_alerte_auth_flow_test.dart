import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/app/router/app_router.dart';
import 'package:urgences_medicales/app/splash_screen.dart';
import 'package:urgences_medicales/core/brand/najd_logo.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/auth_screens.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

class _DelayedLoginSession extends SessionController {
  _DelayedLoginSession(this._loginCompleter);

  final Completer<AuthUser> _loginCompleter;
  bool loginCalled = false;

  @override
  Future<AuthUser?> build() async => null;

  @override
  Future<void> login(String email, String password) async {
    loginCalled = true;
    final user = await _loginCompleter.future;
    state = AsyncData(user);
  }
}

class _LoadingSession extends SessionController {
  @override
  Future<AuthUser?> build() => Completer<AuthUser?>().future;
}

class _CompletableSession extends SessionController {
  _CompletableSession(this._completer);
  final Completer<AuthUser?> _completer;

  @override
  Future<AuthUser?> build() => _completer.future;
}

Widget _wrapApp({required Widget home, required SessionController Function() sessionFactory}) {
  return ProviderScope(
    overrides: [sessionControllerProvider.overrideWith(sessionFactory)],
    child: MaterialApp(
      theme: buildAppTheme(Brightness.light),
      locale: const Locale('fr'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  );
}

void main() {
  testWidgets('SplashScreen affiche NAJD\'ALERTE et Your Emergency Partner', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapApp(home: const SplashScreen(), sessionFactory: _LoadingSession.new));
    await tester.pump(const Duration(milliseconds: 1600));

    expect(find.text("NAJD'ALERTE"), findsOneWidget);
    expect(find.text('Your Emergency Partner'), findsOneWidget);
  });

  testWidgets('LoginScreen affiche tous les éléments NAJD\'ALERTE et l\'overlay Connexion en cours...', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final completer = Completer<AuthUser>();
    final session = _DelayedLoginSession(completer);

    final router = GoRouter(
      initialLocation: '/login',
      routes: [
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(path: '/register', builder: (_, _) => const Scaffold(body: Text('Register'))),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionControllerProvider.overrideWith(() => session)],
        child: MaterialApp.router(
          theme: buildAppTheme(Brightness.light),
          routerConfig: router,
          locale: const Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text("NAJD'ALERTE"), findsOneWidget);
    expect(find.text('Bienvenue'), findsOneWidget);
    expect(find.text('Se souvenir de moi'), findsOneWidget);
    expect(find.text('Mot de passe oublié ?'), findsOneWidget);
    expect(find.text('Ou continuer avec'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('Apple'), findsNothing);
    expect(find.text("S'inscrire"), findsOneWidget);
    expect(find.text("Appel d'urgence rapide (Invité) →"), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'patient@najd.tn');
    await tester.enterText(find.byType(TextFormField).at(1), 'SecretPass2026');
    await tester.ensureVisible(find.text('Se connecter'));
    await tester.tap(find.text('Se connecter'));
    await tester.pump(const Duration(milliseconds: 250));

    expect(session.loginCalled, isTrue);
    expect(find.text('Connexion en cours...'), findsOneWidget);

    completer.complete(
      const AuthUser(id: 'u1', fullName: 'Sami', email: 'patient@najd.tn', role: 'PATIENT'),
    );
    await tester.pumpAndSettle();
  });

  testWidgets('Lien Appel d\'urgence rapide (Invité) ouvre l\'écran d\'urgence invité', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final session = _DelayedLoginSession(Completer<AuthUser>());
    await tester.pumpWidget(_wrapApp(home: const LoginScreen(), sessionFactory: () => session));
    await tester.pump(const Duration(milliseconds: 700));

    await tester.ensureVisible(find.text("Appel d'urgence rapide (Invité) →"));
    await tester.pump();
    await tester.tap(find.text("Appel d'urgence rapide (Invité) →"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text("Appel d'urgence rapide"), findsOneWidget);
    expect(find.text('Appeler une ambulance (190)'), findsOneWidget);
  });

  testWidgets('Hero morphing relie SplashScreen vers LoginScreen et HapticFeedback est déclenché', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final haptics = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments?.toString() ?? 'default');
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final bootCompleter = Completer<AuthUser?>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sessionControllerProvider.overrideWith(() => _CompletableSession(bootCompleter))],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            theme: buildAppTheme(Brightness.light),
            routerConfig: ref.watch(appRouterProvider),
            locale: const Locale('fr'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));

    // Vérifie la présence des deux Hero sur le SplashScreen.
    expect(
      find.byWidgetPredicate((w) => w is Hero && w.tag == najdAmbulanceHeroTag),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate((w) => w is Hero && w.tag == najdBrandTitleHeroTag),
      findsOneWidget,
    );

    // Termine le splash et laisse la transition Hero -> LoginScreen s'effectuer.
    bootCompleter.complete(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('Bienvenue'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Hero && w.tag == najdAmbulanceHeroTag),
      findsOneWidget,
    );

    // Clic sur « Se connecter » -> vibration légère.
    await tester.ensureVisible(find.text('Se connecter'));
    await tester.pump();
    await tester.tap(find.text('Se connecter'));
    await tester.pump();
    expect(haptics, contains('HapticFeedbackType.lightImpact'));

    // Clic sur « Appel d'urgence rapide (Invité) → » -> double vibration battement de cœur.
    haptics.clear();
    await tester.ensureVisible(find.text("Appel d'urgence rapide (Invité) →"));
    await tester.pump();
    await tester.tap(find.text("Appel d'urgence rapide (Invité) →"));
    await tester.pump(const Duration(milliseconds: 200));

    expect(haptics, containsAllInOrder(['HapticFeedbackType.heavyImpact', 'HapticFeedbackType.mediumImpact']));
    await tester.pump(const Duration(milliseconds: 400));
  });
}
