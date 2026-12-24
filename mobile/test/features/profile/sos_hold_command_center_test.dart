import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/profile/domain/patient_profile.dart';
import 'package:urgences_medicales/features/profile/presentation/widgets/sos_hold_command_center.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

void main() {
  final sampleProfile = PatientProfile(
    id: 'p1',
    fullName: 'Elyes Ben Moussa',
    email: 'elyes@test.tn',
    phone: '+216 22 111 222',
    city: 'Tunis',
    bloodType: BloodType.oPos,
    allergies: 'Pénicilline',
    medicalNotes: 'Asthme léger',
  );

  final primaryContact = EmergencyContact(
    id: 'c1',
    fullName: 'Amira Ben Moussa',
    relationship: 'Mère',
    phone: '+216 22 333 444',
    isPrimary: true,
    createdAt: DateTime(2026, 1, 1),
  );

  Widget wrapWidget(Widget child, {List<Uri>? launchedUris}) {
    return ProviderScope(
      overrides: [
        if (launchedUris != null)
          emergencyUriLauncherProvider.overrideWithValue((uri) async {
            launchedUris.add(uri);
            return true;
          }),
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
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );
  }

  test('buildEmergencySmsUri prépare un SMS contenant nom, groupe sanguin et allergies', () {
    final uri = buildEmergencySmsUri(profile: sampleProfile, primaryContact: primaryContact);

    expect(uri.scheme, 'sms');
    expect(uri.path, '+21622333444');
    final body = uri.queryParameters['body']!;
    expect(body, contains('Elyes Ben Moussa'));
    expect(body, contains('O+'));
    expect(body, contains('Pénicilline'));
    expect(body, contains('Asthme léger'));
  });

  testWidgets('relâcher avant 5s annule le SOS et affiche Alerte Annulée', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final launched = <Uri>[];
    await tester.pumpWidget(
      wrapWidget(
        SosHoldCommandCenter(
          profile: sampleProfile,
          primaryContact: primaryContact,
          onAddPrimaryContact: () {},
        ),
        launchedUris: launched,
      ),
    );
    await tester.pump();

    final sosFinder = find.byKey(const ValueKey('sos-hold-button'));
    final gesture = await tester.startGesture(tester.getCenter(sosFinder));
    await tester.pump(const Duration(seconds: 2));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('Alerte Annulée'), findsOneWidget);
    expect(launched, isEmpty);
  });

  testWidgets('maintenir plus de 5s déclenche la vibration SOS, le SMS pré-rempli et la fiche alerte', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final haptics = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments?.toString() ?? 'vibrate');
        }
        return null;
      },
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final launched = <Uri>[];
    await tester.pumpWidget(
      wrapWidget(
        SosHoldCommandCenter(
          profile: sampleProfile,
          primaryContact: primaryContact,
          onAddPrimaryContact: () {},
        ),
        launchedUris: launched,
      ),
    );
    await tester.pump();

    final sosFinder = find.byKey(const ValueKey('sos-hold-button'));
    await tester.ensureVisible(sosFinder);
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(sosFinder));
    await tester.pump(const Duration(milliseconds: 50));
    // Avance de > 5 secondes par tranches pour déclencher le timer et les ticks haptiques.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(launched, hasLength(1));
    expect(launched.first.scheme, 'sms');
    expect(launched.first.path, '+21622333444');
    expect(launched.first.queryParameters['body'], contains('Pénicilline'));
    expect(find.text('ALERTE SOS DÉCLENCHÉE'), findsOneWidget);
    expect(find.text('Envoyer SMS SOS à Amira Ben Moussa'), findsOneWidget);
    expect(haptics, containsAll(['vibrate', 'HapticFeedbackType.heavyImpact']));
  });
}
