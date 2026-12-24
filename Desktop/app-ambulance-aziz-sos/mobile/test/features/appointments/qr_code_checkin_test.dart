import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/core/services/location_service.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';
import 'package:urgences_medicales/features/appointments/presentation/widgets/appointment_qr_card.dart';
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

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  late AppointmentRepository repo;

  setUp(() {
    repo = AppointmentRepositoryImpl(FakeAppointmentRemoteDataSource(), useMockFallback: true);
  });

  group('QR Code Verification & Check-in Logic', () {
    test('vérifie un Pass QR valide pour le bon hôpital', () async {
      final result = await repo.verifyQrCode(token: 'PASS-CONFIRMED101', staffHospitalId: 1);

      expect(result.id, 101);
      expect(result.hospitalId, 1);
      expect(result.checkedIn, isFalse);
    });

    test('refuse la vérification si le Pass QR est scanné par un autre hôpital', () async {
      try {
        await repo.verifyQrCode(token: 'PASS-CONFIRMED101', staffHospitalId: 2);
        fail('Devrait lever une ApiFailure 403');
      } catch (e) {
        expect(e, isA<ApiFailure>());
        final failure = e as ApiFailure;
        expect(failure.status, 403);
        expect(failure.code, 'WRONG_HOSPITAL');
      }
    });

    test('enregistre le check-in et refuse les doublons', () async {
      final firstCheckIn = await repo.checkInAppointment(appointmentId: 101, staffHospitalId: 1);
      expect(firstCheckIn.checkedIn, isTrue);

      try {
        await repo.checkInAppointment(appointmentId: 101, staffHospitalId: 1);
        fail('Devrait lever une ApiFailure 409');
      } catch (e) {
        expect(e, isA<ApiFailure>());
        final failure = e as ApiFailure;
        expect(failure.status, 409);
        expect(failure.code, 'ALREADY_CHECKED_IN');
      }
    });
  });

  testWidgets('affichage de la carte QR Code dans la vue détaillée patient', (tester) async {
    final appt = await repo.getById(101);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sessionControllerProvider.overrideWith(_PatientSession.new),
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
          home: Scaffold(
            body: SingleChildScrollView(
              child: AppointmentQrCard(appointment: appt),
            ),
          ),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Pass QR de confirmation'), findsOneWidget);
    expect(find.text('Présentez ce QR Code à l\'accueil de l\'hôpital lors de votre arrivée.'), findsOneWidget);
  });
}
