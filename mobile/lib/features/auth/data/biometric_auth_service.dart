import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import '../../../core/errors/app_failure.dart';

/// Identifiant biométrique chiffré conservé dans le Keystore de l'appareil.
class EnrolledBiometricAccount {
  const EnrolledBiometricAccount({
    required this.email,
    required this.fullName,
    required this.token,
  });

  final String email;
  final String fullName;
  final String token;
}

class BiometricStatus {
  const BiometricStatus({
    required this.deviceSupported,
    required this.hasFace,
    required this.hasAnyBiometric,
    this.enrolledAccount,
  });

  final bool deviceSupported;
  final bool hasFace;
  final bool hasAnyBiometric;
  final EnrolledBiometricAccount? enrolledAccount;

  bool get isEnrolled => enrolledAccount != null;
}

abstract interface class BiometricAuthService {
  Future<BiometricStatus> getStatus();
  Future<bool> authenticate({required String reason});
  Future<EnrolledBiometricAccount?> readEnrolled();
  Future<void> saveEnrolled(EnrolledBiometricAccount account);
  Future<void> clearEnrolled();
}

class DeviceBiometricAuthService implements BiometricAuthService {
  DeviceBiometricAuthService({
    LocalAuthentication? localAuth,
    FlutterSecureStorage? storage,
  }) : _localAuth = localAuth ?? LocalAuthentication(),
       _storage = storage ?? const FlutterSecureStorage();

  static const _keyEmail = 'auth.biometric.email';
  static const _keyName = 'auth.biometric.full_name';
  static const _keyToken = 'auth.biometric.token';

  final LocalAuthentication _localAuth;
  final FlutterSecureStorage _storage;

  @override
  Future<BiometricStatus> getStatus() async {
    final enrolled = await readEnrolled();
    if (kIsWeb) {
      return BiometricStatus(
        deviceSupported: false,
        hasFace: false,
        hasAnyBiometric: false,
        enrolledAccount: enrolled,
      );
    }

    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      final types = canCheck ? await _localAuth.getAvailableBiometrics() : const <BiometricType>[];
      final hasFace = types.contains(BiometricType.face);
      final hasAny = types.isNotEmpty || canCheck;
      return BiometricStatus(
        deviceSupported: supported,
        hasFace: hasFace,
        hasAnyBiometric: hasAny,
        enrolledAccount: enrolled,
      );
    } catch (_) {
      return BiometricStatus(
        deviceSupported: false,
        hasFace: false,
        hasAnyBiometric: false,
        enrolledAccount: enrolled,
      );
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    if (kIsWeb) {
      throw const ApiFailure(
        status: 400,
        code: 'BIOMETRIC_UNSUPPORTED',
        message: 'La reconnaissance faciale biométrique est disponible uniquement sur smartphone.',
      );
    }

    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        sensitiveTransaction: true,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
          return false;
        case LocalAuthExceptionCode.noBiometricsEnrolled:
          throw const ApiFailure(
            status: 400,
            code: 'NO_BIOMETRICS_ENROLLED',
            message:
                'Aucune reconnaissance faciale ni biométrie enregistrée dans les paramètres Android de ce téléphone.',
          );
        case LocalAuthExceptionCode.noBiometricHardware:
        case LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable:
          throw const ApiFailure(
            status: 400,
            code: 'BIOMETRIC_UNAVAILABLE',
            message: 'Capteur biométrique indisponible sur cet appareil.',
          );
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          throw const ApiFailure(
            status: 423,
            code: 'BIOMETRIC_LOCKED',
            message: 'Biométrie temporairement verrouillée après plusieurs tentatives.',
          );
        default:
          throw ApiFailure(
            status: 400,
            code: 'BIOMETRIC_FAILED',
            message: e.description ?? 'Vérification biométrique impossible.',
          );
      }
    } on PlatformException catch (e) {
      throw ApiFailure(
        status: 400,
        code: 'BIOMETRIC_FAILED',
        message: e.message ?? 'Vérification biométrique impossible.',
      );
    }
  }

  @override
  Future<EnrolledBiometricAccount?> readEnrolled() async {
    final email = await _storage.read(key: _keyEmail);
    final name = await _storage.read(key: _keyName);
    final token = await _storage.read(key: _keyToken);
    if (email == null || email.isEmpty || token == null || token.isEmpty) {
      return null;
    }
    return EnrolledBiometricAccount(
      email: email,
      fullName: (name == null || name.isEmpty) ? email : name,
      token: token,
    );
  }

  @override
  Future<void> saveEnrolled(EnrolledBiometricAccount account) async {
    await _storage.write(key: _keyEmail, value: account.email);
    await _storage.write(key: _keyName, value: account.fullName);
    await _storage.write(key: _keyToken, value: account.token);
  }

  @override
  Future<void> clearEnrolled() async {
    await _storage.delete(key: _keyEmail);
    await _storage.delete(key: _keyName);
    await _storage.delete(key: _keyToken);
  }
}

final biometricAuthServiceProvider = Provider<BiometricAuthService>(
  (_) => DeviceBiometricAuthService(),
);
