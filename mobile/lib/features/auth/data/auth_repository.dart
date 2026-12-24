import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/network/api_guard.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/network/token_store.dart';
import '../domain/auth_user.dart';

/// Connexion, inscription et restauration de session JWT.
class AuthRepository {
  const AuthRepository(this._dio, this._tokens);

  final Dio _dio;
  final TokenStore _tokens;

  Future<AuthUser> login({required String email, required String password}) => guardApi(() async {
    final r = await _dio.post<Object?>('/api/auth/login', data: {'email': email.trim(), 'password': password});
    return _storeSession(r.data);
  });

  Future<AuthUser> loginWithGoogle({String? idToken, String? accessToken}) => guardApi(() async {
    final r = await _dio.post<Object?>(
      '/api/auth/google',
      data: {
        if (idToken != null && idToken.isNotEmpty) 'idToken': idToken,
        if (accessToken != null && accessToken.isNotEmpty) 'accessToken': accessToken,
      },
    );
    return _storeSession(r.data);
  });

  Future<({String biometricToken, AuthUser user})> enrollBiometric() => guardApi(() async {
    final r = await _dio.post<Object?>('/api/auth/biometric/enroll');
    final map = (r.data! as Map).cast<String, Object?>();
    return (
      biometricToken: map['biometricToken']! as String,
      user: AuthUser.fromJson((map['user']! as Map).cast<String, Object?>()),
    );
  });

  Future<void> revokeBiometric() => guardApi(() async {
    await _dio.delete<Object?>('/api/auth/biometric/enroll');
  });

  Future<AuthUser> loginWithBiometric({
    required String email,
    required String biometricToken,
  }) => guardApi(() async {
    final r = await _dio.post<Object?>(
      '/api/auth/biometric/login',
      data: {'email': email.trim(), 'biometricToken': biometricToken},
    );
    return _storeSession(r.data);
  });

  Future<({String message, String? previewUrl})> requestPasswordReset(String email) => guardApi(() async {
    final r = await _dio.post<Object?>(
      '/api/auth/forgot-password',
      data: {'email': email.trim()},
    );
    final map = (r.data! as Map).cast<String, Object?>();
    return (
      message: (map['message'] as String?) ?? 'Code envoyé par e-mail.',
      previewUrl: map['previewUrl'] as String?,
    );
  });

  Future<String> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) => guardApi(() async {
    final r = await _dio.post<Object?>(
      '/api/auth/reset-password',
      data: {
        'email': email.trim(),
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );
    final map = (r.data! as Map).cast<String, Object?>();
    return (map['message'] as String?) ?? 'Mot de passe mis à jour.';
  });

  Future<AuthUser> register({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  }) => guardApi(() async {
    final cleanPhone = phone?.trim();
    final r = await _dio.post<Object?>(
      '/api/auth/register',
      data: {
        'fullName': fullName.trim(),
        'email': email.trim(),
        if (cleanPhone != null && cleanPhone.isNotEmpty) 'phone': cleanPhone,
        'password': password,
      },
    );
    return _storeSession(r.data);
  });

  Future<AuthUser?> restore() async {
    if (await _tokens.read() == null) return null;
    try {
      return await guardApi(() async {
        final r = await _dio.get<Object?>('/api/auth/me');
        return AuthUser.fromJson((r.data! as Map).cast<String, Object?>());
      });
    } on UnauthenticatedFailure {
      await _tokens.clear();
      return null;
    }
  }

  Future<void> logout() => _tokens.clear();

  Future<AuthUser> _storeSession(Object? data) async {
    final map = (data! as Map).cast<String, Object?>();
    await _tokens.write(map['accessToken']! as String);
    return AuthUser.fromJson((map['user']! as Map).cast<String, Object?>());
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(dioProvider), ref.watch(tokenStoreProvider)),
);
