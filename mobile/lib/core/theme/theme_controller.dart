import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../brand/najd_haptics.dart';
import 'app_colors.dart';

/// Contrôleur global du thème (Mode Clair / Mode Sombre) de NAJD'ALERTE.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void toggle() {
    NajdHaptics.loginTap();
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  }

  void setMode(ThemeMode mode) {
    state = mode;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

/// Bouton pilule compact permettant de basculer entre le mode clair et le mode sombre.
class ThemeToggleButton extends ConsumerWidget {
  const ThemeToggleButton({super.key, this.onPeachHeader = false});

  final bool onPeachHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final c = context.colors;

    final bg = onPeachHeader
        ? (isDark ? Colors.white.withValues(alpha: 0.12) : Colors.white.withValues(alpha: 0.85))
        : c.surfaceSunken;
    final fg = onPeachHeader ? (isDark ? Colors.white : c.ink) : c.ink;

    return Tooltip(
      message: isDark ? 'Passer en mode clair' : 'Passer en mode sombre',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => ref.read(themeModeProvider.notifier).toggle(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                key: ValueKey(isDark),
                size: 18,
                color: isDark ? const Color(0xFFFFC107) : fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
