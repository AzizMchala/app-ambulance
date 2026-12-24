import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/core/services/location_service.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';
import 'package:urgences_medicales/features/appointments/presentation/screens/appointment_create_screen.dart';
import 'package:urgences_medicales/features/appointments/presentation/screens/appointment_detail_screen.dart';
import 'package:urgences_medicales/features/appointments/presentation/screens/appointment_home_screen.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/sos/presentation/providers/sos_providers.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

import '../../support/fakes.dart';
import 'appointment_domain_test.dart';

class _PatientSession extends SessionController {
  @override
  Future<AuthUser?> build() async =>
      const AuthUser(id: 1, fullName: 'Aziz Patient', email: 'aziz@test.tn', role: 'PATIENT');
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> pumpWidgetScreen(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(1080, 2400);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sessionControllerProvider.overrideWith(_PatientSession.new),
        appointmentRepositoryProvider.overrideWithValue(
          AppointmentRepositoryImpl(
            FakeAppointmentRemoteDataSource(),
            useMockFallback: true,
          ),
        ),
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
        home: screen,
      ),
    ),
  );
  await settle(tester);
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets('affichage de l\'écran principal des rendez-vous', (tester) async {
    await pumpWidgetScreen(tester, const AppointmentHomeScreen());

    expect(find.text('Mes rendez-vous'), findsWidgets);
    expect(find.text('Prendre un rendez-vous'), findsWidgets);
    expect(find.textContaining('Habib Bourguiba'), findsWidgets);
  });

  testWidgets('affichage de l\'écran de création de rendez-vous', (tester) async {
    await pumpWidgetScreen(tester, const AppointmentCreateScreen());

    expect(find.text('Nouvelle demande'), findsOneWidget);
    expect(find.textContaining('1. ÉTABLISSEMENT'), findsOneWidget);
    expect(find.textContaining('2. DATE'), findsOneWidget);
    expect(find.textContaining('3. CRÉNEAU'), findsOneWidget);
  });

  testWidgets('consultation des détails d\'un rendez-vous', (tester) async {
    await pumpWidgetScreen(tester, const AppointmentDetailScreen(appointmentId: 101));

    expect(find.textContaining('Rendez-vous n° 101'), findsOneWidget);
    expect(find.textContaining('ÉTABLISSEMENT & DATE'), findsOneWidget);
    expect(find.textContaining('DÉTAILS DE LA DEMANDE'), findsOneWidget);
    expect(find.text('Hôpital Habib Bourguiba'), findsWidgets);
  });
}
