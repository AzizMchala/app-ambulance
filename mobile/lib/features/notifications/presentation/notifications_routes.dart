import 'package:go_router/go_router.dart';

import 'notifications_paths.dart';
import 'screens/notification_center_screen.dart';

final notificationsRoutes = <RouteBase>[
  GoRoute(
    path: NotificationsPaths.center,
    builder: (context, state) => const NotificationCenterScreen(),
  ),
];
