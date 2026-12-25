import 'package:go_router/go_router.dart';

import 'screens/staff_shell_screen.dart';
import 'staff_paths.dart';

final List<GoRoute> staffRoutes = [
  GoRoute(
    path: StaffPaths.home,
    builder: (context, state) => StaffShellScreen(tab: state.uri.queryParameters['tab']),
  ),
];
