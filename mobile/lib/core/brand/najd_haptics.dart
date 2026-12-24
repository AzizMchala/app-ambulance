import 'dart:async';

import 'package:flutter/services.dart';

/// Micro-interactions haptiques NAJD'ALERTE pour renforcer le ressenti tactile.
abstract final class NajdHaptics {
  /// Légère vibration tactile au clic sur « Se connecter ».
  static Future<void> loginTap() async {
    await HapticFeedback.lightImpact();
  }

  /// Double vibration rythmée façon battement de cœur (lub-dub) à l'ouverture
  /// du mode « Appel d'urgence rapide (Invité) ».
  static Future<void> heartbeat() async {
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    await HapticFeedback.mediumImpact();
  }
}
