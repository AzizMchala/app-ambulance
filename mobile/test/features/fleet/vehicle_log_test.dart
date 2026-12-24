import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_screen.dart';
import 'package:urgences_medicales/features/ambulance_fleet/repository.dart';
import 'package:urgences_medicales/features/ambulance_fleet/vehicle_log.dart';
import 'package:urgences_medicales/fleet_demo.dart' show MemoryFleet;
import 'package:urgences_medicales/l10n/app_localizations.dart';

void main() {
  test('Consommation entre pleins, appoints et cumul des dépenses', () {
    Item fuel(int km, int level, int qty) => {
      'kind': 'fuel',
      'odometer': km,
      'fuel_level': level,
      'litres': qty,
      'amount': 12.555,
    };
    final log = VehicleLog([
      fuel(1700, 70, 4),
      fuel(1500, 100, 30),
      fuel(1200, 60, 10),
      fuel(1000, 100, 50),
    ]);
    expect(log.distance, 700);
    expect(log.level, 70);
    expect(log.total('amount'), 50.22);
    expect(log.consumption, 8);
    expect(VehicleLog([fuel(10, 100, 40)]).consumption, isNull);
  });
  test('Seuils, expiration et remplacement des échéances', () {
    final log = VehicleLog([
      {'kind': 'reading', 'odometer': 3000},
      {'kind': 'insurance', 'due_date': '2027-01-31'},
      {'kind': 'inspection', 'due_date': '2026-12-31'},
      {'kind': 'oil', 'due_km': 3500},
      {'kind': 'service', 'due_km': 3501, 'due_date': '2027-02-01'},
      {'kind': 'service', 'due_km': 2000},
    ], today: DateTime(2027, 1, 1, 23));
    expect(log.reminders, ['oil']);
    expect(log.alerts('oil'), ['Encore 500 km']);
    expect(log.alerts('service'), isEmpty);
  });
  test('Carnet sans documents, alertes de maintenance conservées', () {
    expect(logSections.keys, ['fuel', 'reading', 'maintenance']);
    final log = VehicleLog([
      {'kind': 'oil', 'due_date': '2027-01-31'},
      {'kind': 'service', 'due_date': '2026-12-31'},
    ], today: DateTime(2027, 1, 1));
    expect(log.alerts('oil'), ['Dans 30 j']);
    expect(log.alerts('service'), ['Échéance dépassée']);
  });
  for (final section in logSections.keys) {
    testWidgets('Carnet mobile · $section', (t) async {
      t.view.physicalSize = const Size(360, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final fake = MemoryFleet();
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            fleetRepository.overrideWithValue(fake),
            fleetData.overrideWith((ref) => fake.read()),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: FleetScreen(section, 1),
          ),
        ),
      );
      await t.pumpAndSettle();
      Future<void> tap(String name) async {
        final f = find.text(name).first;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap(switch (section) {
        'fuel' => 'Ajouter un ravitaillement',
        'reading' => 'Relever le compteur',
        _ => 'Définir l’échéance',
      });
      if (section == 'maintenance') {
        await tap('Date d’échéance');
        await tap('OK');
      }
      final fields = switch (section) {
        'fuel' => ['1024', '100', '23,45', '50,345'],
        'reading' => ['1100', '60'],
        _ => ['3000'],
      };
      for (final (i, v) in fields.indexed) {
        await t.enterText(find.byType(TextFormField).at(i), v);
      }
      await tap('Enregistrer');
      final row = fake.state.rows('logbook').single;
      if (section == 'fuel') expect(row['amount'], 50.345);
      if (section == 'maintenance') expect(row['due_km'], 3000);
      if (section == 'maintenance') expect(row['due_date'], isNotNull);
      if (section == 'reading') expect(row['odometer'], 1100);
      await t.pumpWidget(const SizedBox());
    });
  }
}
