import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/auth/data/auth_repository.dart';
import 'package:urgences_medicales/features/auth/data/biometric_auth_service.dart';
import 'package:urgences_medicales/features/auth/data/google_sign_in_service.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/auth_screens.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/auth/presentation/widgets/biometric_security_card.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

class _FakeGoogleService implements GoogleSignInService {
  bool signInCalled = false;

  @override
  Future<GoogleSignInCredentials?> signIn() async {
    signInCalled = true;
    return const GoogleSignInCredentials(
      idToken: 'fake-google-id-token',
      email: 'sarah@test.tn',
      displayName: 'Sarah Google',
    );
  }

  @override
  Future<void> signOutSilently() async {}
}

class _FakeBiometricService implements BiometricAuthService {
  EnrolledBiometricAccount? _enrolled;
  bool authenticateCalled = false;

  @override
  Future<bool> authenticate({required String reason}) async {
    authenticateCalled = true;
    return true;
  }

  @override
  Future<void> clearEnrolled() async => _enrolled = null;

  @override
  Future<BiometricStatus> getStatus() async => BiometricStatus(
    deviceSupported: true,
    hasFace: true,
    hasAnyBiometric: true,
    enrolledAccount: _enrolled,
  );

  @override
  Future<EnrolledBiometricAccount?> readEnrolled() async => _enrolled;

  @override
  Future<void> saveEnrolled(EnrolledBiometricAccount account) async => _enrolled = account;
}

class _FakeAuthRepo implements AuthRepository {
  String? lastGoogleToken;
  String? lastBioToken;
  String? lastResetEmailRequested;
  String? lastResetCodeConfirmed;
  AuthUser? currentUser;

  @override
  Future<AuthUser> login({required String email, required String password}) async {
    throw UnimplementedError();
  }

  @override
  Future<AuthUser> loginWithGoogle({String? idToken, String? accessToken}) async {
    lastGoogleToken = idToken;
    currentUser = const AuthUser(
      id: 'g-1',
      fullName: 'Sarah Google',
      email: 'sarah@test.tn',
      role: 'PATIENT',
    );
    return currentUser!;
  }

  @override
  Future<({String biometricToken, AuthUser user})> enrollBiometric() async {
    final user =
        currentUser ??
        const AuthUser(id: 'u-1', fullName: 'Amine Face', email: 'amine@test.tn', role: 'PATIENT');
    return (biometricToken: 'bio-token-secret-123456', user: user);
  }

  @override
  Future<void> revokeBiometric() async {}

  @override
  Future<AuthUser> loginWithBiometric({required String email, required String biometricToken}) async {
    lastBioToken = biometricToken;
    currentUser = const AuthUser(
      id: 'u-1',
      fullName: 'Amine Face',
      email: 'amine@test.tn',
      role: 'PATIENT',
    );
    return currentUser!;
  }

  @override
  Future<AuthUser> register({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<AuthUser?> restore() async => null;

  @override
  Future<void> logout() async {}

  @override
  Future<({String message, String? previewUrl})> requestPasswordReset(String email) async {
    lastResetEmailRequested = email;
    return (message: 'Code envoyé à $email.', previewUrl: 'https://ethereal.email/message/demo');
  }

  @override
  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    lastResetCodeConfirmed = code;
    return 'Mot de passe mis à jour.';
  }
}

class _IdleSession extends SessionController {
  _IdleSession([this._initial]);
  final AuthUser? _initial;

  @override
  Future<AuthUser?> build() async => _initial;
}

Widget _wrapRouter({
  required _FakeGoogleService google,
  required _FakeBiometricService bio,
  required _FakeAuthRepo repo,
  AuthUser? initialUser,
  Widget? directChild,
}) {
  if (directChild != null) {
    return ProviderScope(
      overrides: [
        googleSignInServiceProvider.overrideWithValue(google),
        biometricAuthServiceProvider.overrideWithValue(bio),
        authRepositoryProvider.overrideWithValue(repo),
        sessionControllerProvider.overrideWith(() => _IdleSession(initialUser)),
      ],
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
        home: Scaffold(body: directChild),
      ),
    );
  }

  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, _) => const Scaffold(body: Text('Register'))),
    ],
  );

  return ProviderScope(
    overrides: [
      googleSignInServiceProvider.overrideWithValue(google),
      biometricAuthServiceProvider.overrideWithValue(bio),
      authRepositoryProvider.overrideWithValue(repo),
      sessionControllerProvider.overrideWith(() => _IdleSession(initialUser)),
    ],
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
  testWidgets('bouton Google déclenche GoogleSignInService et connecte la session', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final google = _FakeGoogleService();
    final bio = _FakeBiometricService();
    final repo = _FakeAuthRepo();

    await tester.pumpWidget(_wrapRouter(google: google, bio: bio, repo: repo));
    await tester.pump(const Duration(milliseconds: 700));

    final googleBtn = find.text('Google');
    await tester.ensureVisible(googleBtn);
    await tester.tap(googleBtn);
    await tester.pumpAndSettle();

    expect(google.signInCalled, isTrue);
    expect(repo.lastGoogleToken, 'fake-google-id-token');
  });

  testWidgets('BiometricSecurityCard active la reconnaissance faciale puis LoginScreen connecte par visage', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final google = _FakeGoogleService();
    final bio = _FakeBiometricService();
    final repo = _FakeAuthRepo();

    // 1) Activation depuis la carte sécurité du profil connecté.
    await tester.pumpWidget(
      _wrapRouter(
        google: google,
        bio: bio,
        repo: repo,
        initialUser: const AuthUser(
          id: 'u-1',
          fullName: 'Amine Face',
          email: 'amine@test.tn',
          role: 'PATIENT',
        ),
        directChild: const BiometricSecurityCard(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reconnaissance faciale'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(bio.authenticateCalled, isTrue);
    expect((await bio.readEnrolled())?.token, 'bio-token-secret-123456');

    // 2) Connexion sur LoginScreen avec le compte facial enregistré.
    bio.authenticateCalled = false;
    await tester.pumpWidget(_wrapRouter(google: google, bio: bio, repo: repo));
    await tester.pump(const Duration(milliseconds: 700));

    final faceBtn = find.text('Visage • Amine Face');
    expect(faceBtn, findsOneWidget);
    await tester.ensureVisible(faceBtn);
    await tester.tap(faceBtn);
    await tester.pumpAndSettle();

    expect(bio.authenticateCalled, isTrue);
    expect(repo.lastBioToken, 'bio-token-secret-123456');
  });

  testWidgets('Mot de passe oublié envoie un code par e-mail puis réinitialise le mot de passe', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final google = _FakeGoogleService();
    final bio = _FakeBiometricService();
    final repo = _FakeAuthRepo();

    await tester.pumpWidget(_wrapRouter(google: google, bio: bio, repo: repo));
    await tester.pump(const Duration(milliseconds: 700));

    final forgotBtn = find.text('Mot de passe oublié ?');
    await tester.ensureVisible(forgotBtn);
    await tester.tap(forgotBtn);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Adresse e-mail'), 'patient@test.tn');
    await tester.tap(find.text('Envoyer le code par e-mail'));
    await tester.pumpAndSettle();

    expect(repo.lastResetEmailRequested, 'patient@test.tn');
    expect(find.text('Entrer le code reçu'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Code à 6 chiffres'), '654321');
    await tester.enterText(
      find.widgetWithText(TextField, 'Nouveau mot de passe (min. 8 car.)'),
      'NewPassword2026!',
    );
    await tester.tap(find.text('Confirmer le nouveau mot de passe'));
    await tester.pumpAndSettle();

    expect(repo.lastResetCodeConfirmed, '654321');
  });
}
