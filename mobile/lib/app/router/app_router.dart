import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_paths.dart';
import '../../features/admin/presentation/admin_routes.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/auth/presentation/auth_screens.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/profile/presentation/profile_paths.dart';
import '../../features/profile/presentation/profile_routes.dart';
import '../../features/staff/presentation/staff_paths.dart';
import '../../features/staff/presentation/staff_routes.dart';
import '../splash_screen.dart';

CustomTransitionPage<void> _fadeSlidePage(
  GoRouterState state,
  Widget child, {
  Duration duration = const Duration(milliseconds: 420),
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 280),
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: const Cubic(0.22, 1, 0.36, 1));
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Routeur principal : redirection stricte selon le rôle JWT (`PATIENT`, `STAFF`, `ADMIN`).
final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier<AsyncValue<AuthUser?>>(const AsyncLoading());
  ref.listen(sessionControllerProvider, (_, next) => session.value = next, fireImmediately: true);
  ref.onDispose(session.dispose);

  const publicPaths = {'/login', '/register'};

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: session,
    redirect: (context, state) {
      final s = session.value;
      final path = state.matchedLocation;
      if (!s.hasValue) return path == '/splash' ? null : '/splash';

      final user = s.value;
      if (user == null) return publicPaths.contains(path) ? null : '/login';

      if (publicPaths.contains(path) || path == '/splash' || path == '/') {
        return user.homePath;
      }

      if (user.isAdmin) {
        if (path.startsWith(ProfilePaths.home)) return AdminPaths.home;
        return null;
      }

      if (user.isStaff) {
        if (!path.startsWith(StaffPaths.home)) return StaffPaths.home;
        return null;
      }

      // PATIENT : bloqué sur l'espace Staff (/staff) et Admin (/admin).
      if (path.startsWith(StaffPaths.home) || path.startsWith(AdminPaths.home)) {
        return ProfilePaths.home;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', pageBuilder: (context, state) => _fadeSlidePage(state, const SplashScreen())),
      GoRoute(path: '/splash', pageBuilder: (context, state) => _fadeSlidePage(state, const SplashScreen())),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _fadeSlidePage(
          state,
          const LoginScreen(),
          duration: const Duration(milliseconds: 620),
        ),
      ),
      GoRoute(path: '/register', pageBuilder: (context, state) => _fadeSlidePage(state, const RegisterScreen())),
      ...profileRoutes,
      ...staffRoutes,
      ...adminRoutes,
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
