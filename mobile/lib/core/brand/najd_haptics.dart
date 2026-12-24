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

  /// Impulsion tactile à chaque seconde pendant le maintien du bouton SOS (5s).
  static Future<void> sosTick() async {
    await HapticFeedback.mediumImpact();
  }

  /// Séquence de vibration puissante lorsque le bouton SOS dépasse les 5 secondes.
  static Future<void> sosTriggered() async {
    await HapticFeedback.vibrate();
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    await HapticFeedback.vibrate();
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 110));
    await HapticFeedback.heavyImpact();
  }
}
