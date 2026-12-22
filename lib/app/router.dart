import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'app_shell.dart';
import '../features/crew_management/presentation/screens/ambulance_crew_screen.dart';
import '../features/crew_management/presentation/screens/crew_members_management_screen.dart';
import '../features/crew_management/presentation/screens/assign_crew_screen.dart';
import '../features/crew_management/presentation/screens/member_detail_screen.dart';
import '../features/intervention_reports/presentation/screens/reports_list_screen.dart';
import '../features/intervention_reports/presentation/screens/report_form_screen.dart';
import '../features/intervention_reports/presentation/screens/report_detail_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/crew',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      branches: [
        // Branch 1: Crew Management
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/crew',
              builder: (context, state) => const AmbulanceCrewScreen(),
              routes: [
                GoRoute(
                  path: 'members',
                  builder: (context, state) => const CrewMembersManagementScreen(),
                ),
                GoRoute(
                  path: 'assign',
                  builder: (context, state) => const AssignCrewScreen(),
                ),
                GoRoute(
                  path: 'member/:id',
                  builder: (context, state) {
                    final id = state.pathParameters['id'] ?? '';
                    return MemberDetailScreen(memberId: id);
                  },
                ),
              ],
            ),
          ],
        ),

        // Branch 2: Intervention Reports
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/reports',
              builder: (context, state) => const ReportsListScreen(),
              routes: [
                GoRoute(
                  path: 'new',
                  builder: (context, state) => const ReportFormScreen(),
                ),
                GoRoute(
                  path: 'edit/:id',
                  builder: (context, state) {
                    final id = state.pathParameters['id'] ?? '';
                    return ReportFormScreen(reportId: id);
                  },
                ),
                GoRoute(
                  path: 'detail/:id',
                  builder: (context, state) {
                    final id = state.pathParameters['id'] ?? '';
                    return ReportDetailScreen(reportId: id);
                  },
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);
