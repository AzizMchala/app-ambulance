import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/presentation/admin_paths.dart';
import '../../features/admin/presentation/admin_routes.dart';
import '../../features/ambulance_fleet/fleet_screen.dart';
import '../../features/ambulance_fleet/vehicle_history.dart' show isVehicleHistory;
import '../../features/appointments/presentation/appointments_routes.dart';
import '../../features/auth/domain/auth_user.dart';
import '../../features/auth/presentation/auth_screens.dart';
import '../../features/auth/presentation/session_controller.dart';
import '../../features/crew_management/presentation/crew_routes.dart';
import '../../features/intervention_reports/presentation/reports_routes.dart';
import '../../features/notifications/presentation/notifications_routes.dart';
import '../../features/profile/presentation/profile_paths.dart';
import '../../features/profile/presentation/profile_routes.dart';
import '../../features/sos/presentation/sos_routes.dart';
import '../../features/sos_hospital/presentation/hospital_routes.dart';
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

bool _under(String path, List<String> roots) => roots.any((r) => path == r || path.startsWith('$r/'));

/// Écrans du patient, puis du personnel. Le serveur applique la même séparation (403).
const _patientRoots = [ProfilePaths.home, '/sos', '/appointments', '/notifications'];
const _staffRoots = [StaffPaths.home, '/fleet', '/crew', '/reports'];
const _hospitalRoots = ['/hospital'];

/// Routeur principal : redirection stricte selon le rôle JWT (`PATIENT`, `STAFF`, `ADMIN`).
final appRouterProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier<AsyncValue<AuthUser?>>(const AsyncLoading());
  ref.listen(sessionControllerProvider, (_, next) => session.value = next, fireImmediately: true);
  ref.onDispose(session.dispose);

  const publicPaths = {'/login', '/register'};
  String? pendingVehicle;

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: session,
    redirect: (context, state) {
      final s = session.value;
      final path = state.matchedLocation;
      // Un QR code de véhicule ouvert sans session reprend après la connexion.
      if (s.value == null && isVehicleHistory(state.uri.path)) pendingVehicle = state.uri.path;
      if (!s.hasValue) return path == '/splash' ? null : '/splash';

      final user = s.value;
      if (user == null) return publicPaths.contains(path) ? null : '/login';

      if (publicPaths.contains(path) || path == '/splash' || path == '/') {
        final vehicle = pendingVehicle;
        pendingVehicle = null;
        return vehicle != null && !user.isPatient ? vehicle : user.homePath;
      }

      final allowed = [
        if (user.isPatient) ..._patientRoots else ..._staffRoots,
        if (user.isResponder || user.isAdmin) ..._hospitalRoots,
        if (user.isAdmin) AdminPaths.home,
      ];
      return _under(path, allowed) ? null : user.homePath;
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
      ...sosRoutes,
      // Avant `hospitalRoutes` : `/hospital/appointments/…` ne doit pas être lu comme `/hospital/:id`.
      ...appointmentsRoutes,
      ...notificationsRoutes,
      ...staffRoutes,
      ...hospitalRoutes,
      ...fleetRoutes,
      ...crewRoutes,
      ...reportsRoutes,
      ...adminRoutes,
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
