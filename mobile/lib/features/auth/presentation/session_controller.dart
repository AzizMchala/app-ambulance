import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/dio_provider.dart';
import '../data/auth_repository.dart';
import '../data/biometric_auth_service.dart';
import '../data/google_sign_in_service.dart';
import '../domain/auth_user.dart';

/// Durée minimale d'affichage du Splash Screen animé au démarrage.
final splashMinimumDurationProvider = Provider<Duration>((_) => const Duration(seconds: 3));

/// Session partagée de l'application (`null` = déconnecté).
class SessionController extends AsyncNotifier<AuthUser?> {
  @override
  Future<AuthUser?> build() async {
    final sub = ref.read(sessionExpiredProvider).stream.listen((_) => _expire());
    ref.onDispose(sub.cancel);
    final minSplash = ref.read(splashMinimumDurationProvider);
    final restoreFuture = ref.read(authRepositoryProvider).restore();
    if (minSplash > Duration.zero) {
      final results = await Future.wait<Object?>([
        restoreFuture,
        Future<void>.delayed(minSplash),
      ]);
      return results.first as AuthUser?;
    }
    return restoreFuture;
  }

  Future<void> login(String email, String password) async {
    final user = await ref.read(authRepositoryProvider).login(email: email, password: password);
    state = AsyncData(user);
  }

  /// Retourne `true` si la connexion Google a abouti, `false` si annulée par l'utilisateur.
  Future<bool> loginWithGoogle() async {
    final credentials = await ref.read(googleSignInServiceProvider).signIn();
    if (credentials == null) return false;
    final user = await ref.read(authRepositoryProvider).loginWithGoogle(
      idToken: credentials.idToken,
      accessToken: credentials.accessToken,
    );
    state = AsyncData(user);
    return true;
  }

  /// Authentifie via la reconnaissance faciale / biométrie locale si activée sur l'appareil.
  Future<bool> loginWithBiometrics() async {
    final bio = ref.read(biometricAuthServiceProvider);
    final enrolled = await bio.readEnrolled();
    if (enrolled == null) {
      throw const ApiFailure(
        status: 400,
        code: 'BIOMETRIC_NOT_ENROLLED',
        message:
            'Connectez-vous une première fois puis activez la reconnaissance faciale pour déverrouiller par visage.',
      );
    }

    final verified = await bio.authenticate(
      reason: 'Connectez-vous à NAJD\'ALERTE avec votre visage (${enrolled.fullName})',
    );
    if (!verified) return false;

    try {
      final user = await ref.read(authRepositoryProvider).loginWithBiometric(
        email: enrolled.email,
        biometricToken: enrolled.token,
      );
      state = AsyncData(user);
      return true;
    } on UnauthenticatedFailure {
      await bio.clearEnrolled();
      ref.invalidate(biometricStatusProvider);
      rethrow;
    }
  }

  /// Active la reconnaissance faciale sur l'appareil pour le compte connecté.
  Future<bool> enableBiometricLogin() async {
    final bio = ref.read(biometricAuthServiceProvider);
    final verified = await bio.authenticate(
      reason: 'Confirmez votre visage pour activer la connexion par reconnaissance faciale',
    );
    if (!verified) return false;

    final enrolled = await ref.read(authRepositoryProvider).enrollBiometric();
    await bio.saveEnrolled(
      EnrolledBiometricAccount(
        email: enrolled.user.email,
        fullName: enrolled.user.fullName,
        token: enrolled.biometricToken,
      ),
    );
    ref.invalidate(biometricStatusProvider);
    return true;
  }

  /// Désactive la reconnaissance faciale sur cet appareil et révoque le jeton serveur.
  Future<void> disableBiometricLogin() async {
    try {
      await ref.read(authRepositoryProvider).revokeBiometric();
    } catch (_) {
      // Si hors ligne, on supprime tout de même l'enregistrement local.
    }
    await ref.read(biometricAuthServiceProvider).clearEnrolled();
    ref.invalidate(biometricStatusProvider);
  }

  Future<void> register(
    String fullName,
    String email,
    String? phone,
    String password, {
    Future<void> Function()? beforeRedirect,
  }) async {
    final user = await ref.read(authRepositoryProvider).register(
      fullName: fullName,
      email: email,
      phone: phone,
      password: password,
    );
    if (beforeRedirect != null) {
      await beforeRedirect();
    }
    state = AsyncData(user);
  }

  Future<void> logout() async {
    await ref.read(googleSignInServiceProvider).signOutSilently();
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }

  Future<void> _expire() async {
    if (state.value == null) return;
    await ref.read(authRepositoryProvider).logout();
    state = const AsyncData(null);
  }
}

final biometricStatusProvider = FutureProvider<BiometricStatus>((ref) {
  return ref.watch(biometricAuthServiceProvider).getStatus();
});

final sessionControllerProvider = AsyncNotifierProvider<SessionController, AuthUser?>(SessionController.new);
