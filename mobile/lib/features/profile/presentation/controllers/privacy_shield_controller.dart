import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../../core/brand/najd_haptics.dart';

/// Gère la préférence locale `privacy_shield_enabled` (activée par défaut).
class PrivacyShieldController extends Notifier<bool> {
  static const _storageKey = 'najd_privacy_shield_enabled';
  static const _storage = FlutterSecureStorage();

  @override
  bool build() {
    unawaited(_hydrate());
    return true;
  }

  Future<void> _hydrate() async {
    try {
      final raw = await _storage.read(key: _storageKey);
      if (raw == 'false') {
        state = false;
      } else if (raw == 'true') {
        state = true;
      }
    } catch (_) {
      // Ignore en environnement de test sans canal natif de stockage.
    }
  }

  Future<void> setEnabled(bool enabled) async {
    NajdHaptics.loginTap();
    state = enabled;
    try {
      await _storage.write(key: _storageKey, value: enabled ? 'true' : 'false');
    } catch (_) {
      // Ignore en environnement de test.
    }
  }
}

final privacyShieldEnabledProvider = NotifierProvider<PrivacyShieldController, bool>(
  PrivacyShieldController.new,
);
