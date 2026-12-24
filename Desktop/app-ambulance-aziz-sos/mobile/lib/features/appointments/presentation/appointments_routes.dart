import 'package:go_router/go_router.dart';

import 'appointments_paths.dart';
import 'screens/appointment_create_screen.dart';
import 'screens/appointment_detail_screen.dart';
import 'screens/appointment_edit_screen.dart';
import 'screens/appointment_home_screen.dart';
import 'screens/appointment_modification_request_screen.dart';
import 'screens/hospital_appointment_search_screen.dart';
import 'screens/hospital_modifications_screen.dart';
import 'screens/hospital_new_requests_screen.dart';
import 'screens/hospital_schedule_management_screen.dart';
import 'screens/hospital_statistics_dashboard_screen.dart';
import 'screens/patient_modifications_screen.dart';
import 'screens/qr_scanner_screen.dart';

final appointmentsRoutes = <RouteBase>[
  GoRoute(
    path: AppointmentsPaths.home,
    builder: (context, state) => const AppointmentHomeScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.create,
    builder: (context, state) => const AppointmentCreateScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.myModifications,
    builder: (context, state) => const PatientModificationsScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.hospitalRequests,
    builder: (context, state) => const HospitalNewRequestsScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.hospitalModifications,
    builder: (context, state) => const HospitalModificationsScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.hospitalSearch,
    builder: (context, state) => const HospitalAppointmentSearchScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.hospitalStatistics,
    builder: (context, state) => const HospitalStatisticsDashboardScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.hospitalSchedule,
    builder: (context, state) => const HospitalScheduleManagementScreen(),
  ),
  GoRoute(
    path: AppointmentsPaths.scanQr,
    builder: (context, state) => const QrScannerScreen(),
  ),
  GoRoute(
    path: '/appointments/:id',
    builder: (context, state) {
      final id = int.parse(state.pathParameters['id']!);
      return AppointmentDetailScreen(appointmentId: id);
    },
  ),
  GoRoute(
    path: '/appointments/:id/edit',
    builder: (context, state) {
      final id = int.parse(state.pathParameters['id']!);
      return AppointmentEditScreen(appointmentId: id);
    },
  ),
  GoRoute(
    path: '/appointments/:id/request-modification',
    builder: (context, state) {
      final id = int.parse(state.pathParameters['id']!);
      return AppointmentModificationRequestScreen(appointmentId: id);
    },
  ),
];
