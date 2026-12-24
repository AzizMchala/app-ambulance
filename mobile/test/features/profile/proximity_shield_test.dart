import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/profile/data/proximity_sensor_service.dart';
import 'package:urgences_medicales/features/profile/domain/patient_profile.dart';
import 'package:urgences_medicales/features/profile/domain/profile_repository.dart';
import 'package:urgences_medicales/features/profile/presentation/providers/profile_providers.dart';
import 'package:urgences_medicales/features/profile/presentation/screens/profile_screen.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

class _FakeProximitySensorService extends ProximitySensorService {
  final _controller = StreamController<PrivacySensorReading>.broadcast();

  void emitNear(bool isNear) => _controller.add(
        PrivacySensorReading(masked: isNear, proximityNear: isNear),
      );

  void dispose() => _controller.close();

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String> sensorSummary() async => 'Proximity Sensor';

  @override
  Stream<bool> watchIsNear() => _controller.stream.map((r) => r.masked);

  @override
  Stream<PrivacySensorReading> watchReading() => _controller.stream;
}

class _TestSession extends SessionController {
  @override
  Future<AuthUser?> build() async => const AuthUser(
        id: 'u1',
        fullName: 'Elyes Ben Moussa',
        email: 'elyes@test.tn',
        role: 'PATIENT',
      );
}

class _TestProfileRepo implements ProfileRepository {
  @override
  Future<PatientProfile> getProfile() async => PatientProfile(
        id: 'u1',
        fullName: 'Elyes Ben Moussa',
        email: 'elyes@test.tn',
        bloodType: BloodType.oPos,
        allergies: 'Pénicilline',
        updatedAt: DateTime(2026, 12, 1),
      );

  @override
  Future<PatientProfile> updateProfile(UpdateProfileInput input) => getProfile();

  @override
  Future<List<EmergencyContact>> listContacts() async => const [];

  @override
  Future<EmergencyContact> createContact(EmergencyContactInput input) => throw UnimplementedError();

  @override
  Future<EmergencyContact> updateContact(String id, EmergencyContactInput input) => throw UnimplementedError();

  @override
  Future<void> deleteContact(String id) async {}
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  testWidgets('Capteur de proximité masque puis révèle la carte médicale et respecte le switch', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final sensor = _FakeProximitySensorService();
    addTearDown(sensor.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionControllerProvider.overrideWith(_TestSession.new),
          profileRepositoryProvider.overrideWithValue(_TestProfileRepo()),
          proximitySensorServiceProvider.overrideWithValue(sensor),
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
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // État initial : capteur actif, carte visible (opacity == 0).
    expect(find.text('Capteur actif • Protégé'), findsOneWidget);
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first).opacity,
      0.0,
    );

    // Main proche du capteur -> bouclier actif (opacity == 1.0).
    sensor.emitNear(true);
    await tester.pumpAndSettle();

    expect(find.text('Objet proche • Masqué'), findsOneWidget);
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first).opacity,
      1.0,
    );

    // Main éloignée -> bouclier masqué à nouveau.
    sensor.emitNear(false);
    await tester.pumpAndSettle();

    expect(find.text('Capteur actif • Protégé'), findsOneWidget);
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first).opacity,
      0.0,
    );

    // Désactivation via le Switch -> la proximité ne masque plus rien.
    final shieldSwitch = find.byType(Switch).first;
    await tester.scrollUntilVisible(
      shieldSwitch,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(shieldSwitch);
    await tester.pumpAndSettle();

    expect(find.text('Désactivé'), findsOneWidget);
    sensor.emitNear(true);
    await tester.pumpAndSettle();

    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity).first).opacity,
      0.0,
    );
  });
}
