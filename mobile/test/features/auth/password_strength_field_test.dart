import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/auth_screens.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/auth/presentation/widgets/password_strength_field.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

class _MockRegisterSession extends SessionController {
  bool registerCalled = false;

  @override
  Future<AuthUser?> build() async => null;

  @override
  Future<void> register(
    String fullName,
    String email,
    String? phone,
    String password, {
    Future<void> Function()? beforeRedirect,
  }) async {
    registerCalled = true;
    if (beforeRedirect != null) await beforeRedirect();
    state = AsyncData(AuthUser(id: 'u1', fullName: fullName, email: email, phone: phone, role: 'PATIENT'));
  }
}

Widget _wrapRegister(_MockRegisterSession session) {
  final router = GoRouter(
    initialLocation: '/register',
    routes: [
      GoRoute(path: '/register', builder: (_, _) => const RegisterScreen()),
      GoRoute(path: '/login', builder: (_, _) => const Scaffold(body: Text('Login'))),
    ],
  );
  return ProviderScope(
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
  );
}

void main() {
  test('assessPassword détecte les motifs courants, mots faibles et mots de passe robustes', () {
    expect(assessPassword('').strength, PasswordStrength.empty);
    expect(assessPassword('abc').strength, PasswordStrength.tooShort);
    expect(assessPassword('12345678').strength, PasswordStrength.weak);
    expect(assessPassword('12345678').isCommonPattern, isTrue);
    expect(assessPassword('motdepasse1').isCommonPattern, isTrue);
    expect(assessPassword('Soleil!42').strength, PasswordStrength.fair);
    expect(assessPassword('mon dossier urgence').strength, PasswordStrength.strong);
    expect(assessPassword('Tunis!2026#Med').strength, PasswordStrength.strong);
  });

  testWidgets('RegisterScreen bloque la soumission si mot de passe faible puis accepte un mot de passe robuste', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final session = _MockRegisterSession();
    await tester.pumpWidget(_wrapRegister(session));
    await tester.pumpAndSettle();

    expect(find.text('12+ caractères ou quelques mots simples fonctionnent bien.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'Elyes Ben Moussa');
    await tester.enterText(find.byType(TextFormField).at(1), 'elyes@test.tn');
    await tester.enterText(find.byType(TextFormField).at(3), '12345678');
    await tester.pumpAndSettle();

    expect(find.text('Motif courant. La longueur bat les symboles.'), findsOneWidget);

    await tester.ensureVisible(find.text('Créer mon compte'));
    await tester.tap(find.text('Créer mon compte'));
    await tester.pumpAndSettle();
    expect(session.registerCalled, isFalse);

    await tester.enterText(find.byType(TextFormField).at(3), 'soleil calme urgence 2026');
    await tester.pumpAndSettle();
    expect(find.text('Robuste. La longueur protège votre dossier.'), findsOneWidget);

    await tester.ensureVisible(find.text('Créer mon compte'));
    await tester.tap(find.text('Créer mon compte'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Compte créé'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 650));
    expect(session.registerCalled, isTrue);
  });
}
