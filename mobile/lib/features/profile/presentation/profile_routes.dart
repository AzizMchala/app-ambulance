import 'package:go_router/go_router.dart';

import 'profile_paths.dart';
import 'screens/profile_screen.dart';

final profileRoutes = <RouteBase>[
  GoRoute(path: ProfilePaths.home, builder: (context, state) => const ProfileScreen()),
];
