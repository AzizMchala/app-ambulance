import 'package:go_router/go_router.dart';

import 'patient_map_screen.dart';

/// Carte orientée au gyroscope, réservée au personnel par la redirection globale.
final crewRoutes = <RouteBase>[
  GoRoute(
    path: '/crew/map/:missionId',
    redirect: (_, state) => int.tryParse(state.pathParameters['missionId']!) == null ? '/staff' : null,
    builder: (_, state) => PatientMapScreen(missionId: int.parse(state.pathParameters['missionId']!)),
  ),
];
