import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/app_config.dart';
import '../../../core/errors/app_failure.dart';

/// Jetons retournés par Google après sélection du compte.
class GoogleSignInCredentials {
  const GoogleSignInCredentials({
    this.idToken,
    this.accessToken,
    this.email,
    this.displayName,
  });

  final String? idToken;
  final String? accessToken;
  final String? email;
  final String? displayName;
}

abstract interface class GoogleSignInService {
  Future<GoogleSignInCredentials?> signIn();
  Future<void> signOutSilently();
}

class NativeGoogleSignInService implements GoogleSignInService {
  NativeGoogleSignInService()
    : _googleSignIn = GoogleSignIn(
        scopes: const ['email', 'profile'],
        serverClientId: (!kIsWeb && AppConfig.googleServerClientId.isNotEmpty)
            ? AppConfig.googleServerClientId
            : null,
        clientId: switch (defaultTargetPlatform) {
          _ when kIsWeb => _orNull(AppConfig.googleServerClientId),
          TargetPlatform.iOS => _orNull(AppConfig.googleIosClientId),
          _ => null,
        },
      );

  final GoogleSignIn _googleSignIn;

  static String? _orNull(String value) => value.isEmpty ? null : value;

  /// Sur iPhone, le SDK Google arrête l'application s'il n'a pas d'identifiant iOS.
  static bool get isSupported =>
      kIsWeb || defaultTargetPlatform != TargetPlatform.iOS || AppConfig.googleIosClientId.isNotEmpty;

  @override
  Future<GoogleSignInCredentials?> signIn() async {
    if (!isSupported || (!kIsWeb && AppConfig.googleServerClientId.isEmpty)) {
      throw const ApiFailure(
        status: 400,
        code: 'GOOGLE_NOT_CONFIGURED',
        message: 'GOOGLE_SERVER_CLIENT_ID manquant dans la configuration de build.',
      );
    }

    try {
      final account = await _googleSignIn.signIn();
      if (account == null) return null;

      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;

      if ((idToken == null || idToken.isEmpty) && (accessToken == null || accessToken.isEmpty)) {
        throw const ApiFailure(
          status: 400,
          code: 'GOOGLE_TOKEN_MISSING',
          message: 'Impossible de récupérer le jeton de sécurité Google.',
        );
      }

      return GoogleSignInCredentials(
        idToken: idToken,
        accessToken: accessToken,
        email: account.email,
        displayName: account.displayName,
      );
    } on PlatformException catch (e) {
      if (e.code == GoogleSignIn.kSignInCanceledError) {
        return null;
      }
      if (e.code == GoogleSignIn.kNetworkError) {
        throw const NetworkFailure();
      }
      throw ApiFailure(
        status: 400,
        code: 'GOOGLE_AUTH_FAILED',
        message: e.message ?? 'Connexion Google impossible (${e.code}).',
      );
    }
  }

  @override
  Future<void> signOutSilently() async {
    if (!isSupported) return;
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Ignorer les erreurs silencieuses à la déconnexion.
    }
  }
}

final googleSignInServiceProvider = Provider<GoogleSignInService>(
  (_) => NativeGoogleSignInService(),
);
