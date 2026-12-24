import 'package:go_router/go_router.dart';

import 'admin_paths.dart';
import 'screens/admin_dashboard_screen.dart';

final List<GoRoute> adminRoutes = [
  GoRoute(
    path: AdminPaths.home,
    builder: (context, state) => const AdminDashboardScreen(),
  ),
];
