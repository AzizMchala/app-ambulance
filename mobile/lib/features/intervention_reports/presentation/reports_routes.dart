import 'package:go_router/go_router.dart';

import '../domain/intervention_report.dart';
import 'screens/report_detail_screen.dart';
import 'screens/report_form_screen.dart';

export 'reports_paths.dart';

/// Rapports d'intervention, réservés au personnel par la redirection globale.
final reportsRoutes = <RouteBase>[
  GoRoute(
    path: '/reports/new',
    redirect: (_, state) => state.extra is ReportableMission ? null : '/staff',
    builder: (_, state) => ReportFormScreen(mission: state.extra! as ReportableMission),
  ),
  GoRoute(path: '/reports/:id', builder: (_, state) => ReportDetailScreen(id: state.pathParameters['id']!)),
  GoRoute(path: '/reports/:id/edit', builder: (_, state) => ReportFormScreen(reportId: state.pathParameters['id'])),
];
