
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/appointments/presentation/appointments_routes.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/auth/presentation/auth_screens.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/notifications/presentation/notifications_routes.dart';
import '../../features/sos/presentation/sos_routes.dart';
import '../../features/sos_hospital/presentation/hospital_routes.dart';
import '../splash_screen.dart';

/// Routeur principal de l'application commune.
final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier<AsyncValue<AuthUser?>>(
    const AsyncLoading(),
  );

  ref.listen(
    sessionControllerProvider,
        (_, next) => session.value = next,
    fireImmediately: true,
  );

  ref.onDispose(session.dispose);

  const publicPaths = {'/login', '/register'};

  final router = GoRouter(
    initialLocation: '/sos',
    refreshListenable: session,

    redirect: (context, state) {
      final s = session.value;
      final path = state.matchedLocation;

      // Session restoration in progress.
      if (!s.hasValue) {
        return path == '/splash' ? null : '/splash';
      }

      final user = s.value;

      // Unauthenticated users.
      if (user == null) {
        if (kDebugMode) return null;
        return publicPaths.contains(path) ? null : '/login';
      }

      // Role-based navigation.
      final home = user.isResponder
          ? HospitalPaths.home
          : SosPaths.home;

      if (publicPaths.contains(path) ||
          path == '/splash' ||
          path == '/') {
        return home;
      }

      if (user.isResponder &&
          path.startsWith(SosPaths.home)) {
        return home;
      }

      if (!user.isResponder &&
          path.startsWith(HospitalPaths.home)) {
        return home;
      }

      return null;
    },

    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      ...sosRoutes,
      ...hospitalRoutes,
      ...appointmentsRoutes,
      ...notificationsRoutes,
    ],
  );

  ref.onDispose(router.dispose);

  return router;
});
