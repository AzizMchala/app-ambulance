import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/core/services/location_service.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_draft.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';
import 'package:urgences_medicales/features/appointments/presentation/screens/hospital_schedule_management_screen.dart';
import 'package:urgences_medicales/features/appointments/presentation/widgets/time_slot_picker.dart';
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

  group('Time Slots Calculation & Double Booking Prevention', () {
    test('calcule la disponibilité des créneaux par hôpital et service', () async {
      final date = DateTime.now().add(const Duration(days: 3));
      final slots = await repo.getAvailableSlots(
        hospitalId: 1,
        department: 'Cardiologie',
        date: date,
      );

      expect(slots, isNotEmpty);
      expect(slots.any((s) => s.slot == '09:00 - 09:30'), isTrue);
    });

    test('bloque la création d un deuxième rendez-vous sur le même créneau', () async {
      final date = DateTime.now().add(const Duration(days: 4));

      final draft = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: date,
        timeSlot: '10:00 - 10:30',
        reason: 'Consultation Cardio 1',
      );

      // Première réservation
      await repo.create(draft);

      // Les créneaux mis à jour doivent afficher 10:00 - 10:30 comme occupé (isAvailable = false)
      final slots = await repo.getAvailableSlots(
        hospitalId: 1,
        department: 'Cardiologie',
        date: date,
      );

      final slot1000 = slots.firstWhere((s) => s.slot == '10:00 - 10:30');
      expect(slot1000.isAvailable, isFalse);
    });
  });

  testWidgets('affichage du sélecteur de créneaux TimeSlotPicker', (tester) async {
    final slots = await repo.getAvailableSlots(
      hospitalId: 1,
      department: 'Cardiologie',
      date: DateTime.now().add(const Duration(days: 2)),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TimeSlotPicker(
              slots: slots,
              selectedSlot: '09:00 - 09:30',
              onSlotSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Créneaux horaires'), findsOneWidget);
    expect(find.text('09:00 - 09:30'), findsOneWidget);
  });

  testWidgets('affichage de l écran de gestion du planning hôpital', (tester) async {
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
          home: const HospitalScheduleManagementScreen(hospitalId: 1),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Configuration du planning'), findsOneWidget);
    expect(find.text('Heures de réception'), findsOneWidget);
    expect(find.text('Bloquer une date ou un créneau'), findsOneWidget);
  });
}
