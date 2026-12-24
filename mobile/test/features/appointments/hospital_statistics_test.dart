import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/core/services/location_service.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';
import 'package:urgences_medicales/features/appointments/presentation/screens/hospital_statistics_dashboard_screen.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/sos/presentation/providers/sos_providers.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

import '../../support/fakes.dart';
import 'appointment_domain_test.dart';

class _ResponderSession extends SessionController {
  @override
  Future<AuthUser?> build() async =>
      const AuthUser(id: 2, fullName: 'Équipe Régulation', email: 'hopital@test.tn', role: 'RESPONDER');
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  late AppointmentRepository repo;

  setUp(() {
    repo = AppointmentRepositoryImpl(FakeAppointmentRemoteDataSource(), useMockFallback: true);
  });

  group('Hospital Statistics Calculation', () {
    test('calcule correctement les statistiques totales et mensuelles', () async {
      final currentYear = DateTime.now().year;
      final stats = await repo.getHospitalStatistics(hospitalId: 1, year: currentYear);

      expect(stats.selectedYear, currentYear);
      expect(stats.totalAppointments, greaterThanOrEqualTo(1));
      expect(stats.monthlyBreakdown.length, 12);
      expect(stats.confirmedAppointments + stats.pendingAppointments + stats.cancelledAppointments, stats.totalAppointments);
    });
  });

  testWidgets('affichage du tableau de bord statistique hôpital', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sessionControllerProvider.overrideWith(_ResponderSession.new),
          appointmentRepositoryProvider.overrideWithValue(repo),
          sosRepositoryProvider.overrideWithValue(FakeSosRepository()),
          locationServiceProvider.overrideWithValue(FakeLocationService(serviceEnabled: false)),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          locale: const Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const HospitalStatisticsDashboardScreen(hospitalId: 1),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Statistiques d\'activité'), findsOneWidget);
    expect(find.text('TOTAL RDV'), findsOneWidget);
    expect(find.text('CONFIRMÉS'), findsOneWidget);
    expect(find.text('EN ATTENTE'), findsOneWidget);
    expect(find.text('ANNULÉS'), findsOneWidget);
    expect(find.text('Rendez-vous mensuels'), findsOneWidget);
    expect(find.text('Statistiques complémentaires'), findsOneWidget);
  });
}
