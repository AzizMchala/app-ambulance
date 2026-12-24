import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/core/services/location_service.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_draft.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_status.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';
import 'package:urgences_medicales/features/appointments/presentation/screens/hospital_modifications_screen.dart';
import 'package:urgences_medicales/features/appointments/presentation/screens/hospital_new_requests_screen.dart';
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

  group('Page One: New Appointment Requests', () {
    test('acceptation d une nouvelle demande par le personnel hospitalier', () async {
      final date = DateTime.now().add(const Duration(days: 3));
      final appt = await repo.create(AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: date,
        timeSlot: '14:00 - 14:30',
        reason: 'Nouvelle demande test',
      ));

      expect(appt.status, AppointmentStatus.pending);

      // Le personnel accepte la demande
      final accepted = await repo.decideAppointment(
        appointmentId: appt.id,
        status: AppointmentStatus.confirmed,
      );

      expect(accepted.status, AppointmentStatus.confirmed);
      expect(accepted.qrToken, isNotNull);
    });

    testWidgets('affichage de la page 1 : Demandes de rendez-vous', (tester) async {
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
            home: const HospitalNewRequestsScreen(hospitalId: 1),
          ),
        ),
      );
      await settle(tester);

      expect(find.text('Nouvelles demandes de RDV'), findsOneWidget);
      expect(find.text('En attente'), findsOneWidget);
    });
  });

  group('Page Two: Appointment Modification Requests', () {
    testWidgets('affichage de la page 2 : Demandes de modification', (tester) async {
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
            home: const HospitalModificationsScreen(hospitalId: 1),
          ),
        ),
      );
      await settle(tester);

      expect(find.text('Demandes de modification'), findsOneWidget);
    });
  });
}
