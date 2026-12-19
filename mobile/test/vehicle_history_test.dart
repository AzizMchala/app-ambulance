import 'package:urgences_medicales/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_screen.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/features/ambulance_fleet/vehicle_history.dart';
import 'package:urgences_medicales/features/ambulance_fleet/repository.dart';
import 'package:urgences_medicales/fleet_demo.dart' show MemoryFleet;

void main() {
  const code = '12345678-1234-4321-9123-123456789abc';
  test('Le scanner extrait uniquement la route de la flotte', () {
    expect(scannedPath(historyUrl(code)), historyPath(code));
    expect(scannedPath('https://example.test/#/fleet/history/42'), isNull);
    expect(scannedPath('https://example.test/#/login'), isNull);
    expect(
      scannedPath('https://example.test/#/fleet/history/$code?extra=1'),
      isNull,
    );
  });
  testWidgets('Depuis la fiche, ouvrir le carnet puis le QR du bon véhicule', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 820);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final key = Platform.environment['TEST_VEHICLE_KEY'] ?? code;
    final fake = MemoryFleet();
    final car = fake.state.rows('vehicles').single;
    car['qr_key'] = key;
    car['plate_number'] =
        Platform.environment['TEST_VEHICLE_PLATE'] ?? car['plate_number'];
    final router = GoRouter(
      initialLocation: '/fleet/vehicle?id=1',
      routes: fleetRoutes,
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fleetData.overrideWith((ref) => fake.read()),
          historyProvider(key).overrideWith(
            (ref) async => {
              ...car,
              'created_at': '2026-12-01T10:00:00Z',
              for (final table in [
                'missions',
                'logbook',
                'equipment',
                'events',
                'slots',
              ])
                table: <Item>[],
            },
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: buildAppTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('QR code'));
    await t.pumpAndSettle();
    expect(find.text('Copier le lien'), findsOneWidget);
    await t.tap(find.text('Fermer'));
    await t.pumpAndSettle();
    await t.tap(find.text('QR code et historique'));
    await t.pumpAndSettle();
    expect(router.state.uri.path, historyPath(key));
    await t.tap(find.text('Afficher le QR code'));
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text(car['plate_number'] as String),
      ),
      findsOneWidget,
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('QR lisible et historique filtrable sur téléphone', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final fake = MemoryFleet();
    final data = <String, dynamic>{
      ...fake.state.rows('vehicles').first,
      'created_at': '2026-12-01T10:00:00Z',
      'driver': 'Test',
      'team': 'Nord',
      'logbook': <Item>[
        {
          'kind': 'fuel',
          'recorded_at': '2026-12-05T08:00:00Z',
          'odometer': 1500,
          'fuel_level': 90,
          'litres': 50,
          'amount': 105,
        },
      ],
      'missions': <Item>[
        {
          'assigned_at': '2026-12-03T19:00:00Z',
          'status': 'COMPLETED',
          'completed_at': '2026-12-03T20:00:00Z',
        },
      ],
      'slots': <Item>[],
      'events': <Item>[],
      'equipment': <Item>[],
    };
    await t.pumpWidget(
      ProviderScope(
        overrides: [historyProvider(code).overrideWith((ref) async => data)],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const VehicleHistory(code),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Afficher le QR code'));
    await t.pumpAndSettle();
    expect(find.text('Copier le lien'), findsOneWidget);
    await t.tap(find.text('Fermer'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Missions'));
    await t.tap(find.text('Missions'));
    await t.pumpAndSettle();
    expect(find.text('Début de mission'), findsOneWidget);
    expect(find.text('Carburant'), findsNothing);
    await t.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: const ValueKey('qr'),
            child: vehicleQr(
              Platform.environment['TEST_VEHICLE_KEY'] ?? code,
              280,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('qr')),
    );
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      expect(bytes, isNotNull);
      final export = Platform.environment['TEST_QR_PNG'];
      if (export != null) {
        await File(export).writeAsBytes(bytes!.buffer.asUint8List());
      }
    });
  });
}
