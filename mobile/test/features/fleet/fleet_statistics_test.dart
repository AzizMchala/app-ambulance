import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_screen.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_statistics.dart';
import 'package:urgences_medicales/features/ambulance_fleet/mission_activity.dart';
import 'package:urgences_medicales/features/ambulance_fleet/repository.dart';
import 'package:urgences_medicales/fleet_demo.dart' show MemoryFleet;
import 'package:urgences_medicales/l10n/app_localizations.dart';

void main() {
  final now = DateTime.utc(2026, 12, 19, 17, 30);
  const period = Duration(minutes: 30);
  String before(int minutes) =>
      now.subtract(Duration(minutes: minutes)).toIso8601String();
  Item job(int car, int from, int? end, {bool cancelled = false}) => {
    'ambulance_id': car,
    'status': cancelled
        ? 'CANCELLED'
        : end == null
        ? 'ASSIGNED'
        : 'COMPLETED',
    'assigned_at': before(from),
    'completed_at': end == null ? null : before(end),
    'active_flag': end == null ? 1 : null,
  };
  Item fixture() => MemoryFleet().state
    ..['vehicles'] = <Item>[
      {'id': 1, 'label': 'Nord', 'body_style': 'VAN', 'governorate': 'Bizerte'},
      {'id': 2, 'label': 'Sud', 'body_style': 'SUV', 'governorate': 'Gabès'},
      {'id': 3, 'label': 'Centre', 'body_style': 'SEDAN'},
    ]
    ..['missions'] = <Item>[
      job(1, 10, null),
      job(1, 50, 20),
      job(1, 55, 42),
      job(2, 29, 28),
      job(2, 18, 12),
      job(2, 10, 2, cancelled: true),
      job(3, 5, 0, cancelled: true),
      job(4, 27, null),
    ];

  test('Temps cumulé borné à la période et à chaque affectation', () {
    final lines = missionActivity(
      fixture(),
      now: now,
      period: period,
      metric: ActivityMetric.duration,
    );
    expect(lines.map((l) => l.total), [1200, 420, 0]);
    expect(lines.first.valueAt(0), 0);
    expect(lines.first.valueAt(.5), 600);
    expect(lines.first.valueAt(.75), closeTo(750, .01));
    expect(lines.first.valueAt(1), 1200);
    expect(
      missionActivity(
        fixture(),
        now: now,
        period: const Duration(hours: 1),
        metric: ActivityMetric.duration,
      ).first.total,
      45 * 60, // Les deux premières affectations se chevauchent.
    );
  });

  test('La courbe des missions ne monte qu’à la clôture', () {
    final lines = missionActivity(
      fixture(),
      now: now,
      period: period,
      metric: ActivityMetric.completed,
    );
    expect(lines.map((l) => l.total), [2, 1, 0]);
    expect(lines.first.vehicle['label'], 'Sud');
    expect(lines.first.valueAt(.59), 1);
    expect(lines.first.valueAt(.6), 2);
    expect(lines.first.valueAt(1), 2);
  });

  testWidgets('Flotte puis statistiques sur téléphone, filtres et sélection', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> settle() async {
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      await t.pump();
    }

    final fake = MemoryFleet();
    fake.state.rows('vehicles').add({
      ...fake.state.rows('vehicles').single,
      'id': 2,
      'label': 'Unité Sud',
      'plate_number': 'DEMO-2',
    });
    fake.state.rows('missions').add({
      'ambulance_id': 1,
      'status': 'ASSIGNED',
      'active_flag': 1,
      'assigned_at': DateTime.now()
          .toUtc()
          .subtract(const Duration(hours: 2))
          .toIso8601String(),
    });
    final router = GoRouter(
      initialLocation: '/fleet/list',
      routes: fleetRoutes,
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [fleetData.overrideWith((ref) => fake.read())],
        child: MaterialApp.router(
          routerConfig: router,
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
        ),
      ),
    );
    // La carte de la flotte peut encore charger ses ressources.
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Statistiques'));
    await settle();
    expect(router.state.uri.path, '/fleet/statistics');
    expect(find.text('En tête · Unité Tunis · 0,50 h'), findsOneWidget);
    expect(find.text('Temps affecté'), findsOneWidget);
    expect(find.text('Nombre de missions'), findsOneWidget);
    expect(find.textContaining('Classement'), findsNothing);
    expect(find.text('Temps cumulé (h)'), findsOneWidget);
    final chart = find.bySemanticsLabel('Évolution sur 30 min');
    final area = t.getRect(chart);
    await t.tapAt(area.center + const Offset(7.5, 0));
    await settle();
    expect(find.text('0,25 h'), findsOneWidget);
    await t.tap(find.text('1 h'));
    await settle();
    expect(find.text('En tête · Unité Tunis · 1,00 h'), findsOneWidget);
    await t.tap(find.text('Nombre de missions'));
    await settle();
    expect(find.text('Aucune mission terminée'), findsOneWidget);
    await t.ensureVisible(find.text('Unité Tunis'));
    await settle();
    await t.tap(find.text('Unité Tunis'));
    await settle();
    expect(find.text('Comparer'), findsOneWidget);
    expect(find.text('Unité Sud'), findsNothing);
    await t.tap(find.text('Comparer'));
    await settle();
    expect(find.text('Comparer'), findsNothing);
    expect(find.text('Unité Sud'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Actualisation avec animation et fenêtre vide en thème sombre', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Future<void> load(Item state) async {
      await t.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.dark),
          home: Scaffold(
            body: ListView(
              children: [FleetStatistics(data: state, now: now)],
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 400));
      expect(t.takeException(), isNull);
    }

    await load(fixture());
    expect(find.text('En tête · Nord · 0,33 h'), findsOneWidget);
    await load(fixture()..['missions'] = <Item>[]);
    expect(find.text('Aucune affectation'), findsOneWidget);
    await load(fixture()..['vehicles'] = <Item>[]);
    expect(find.text('Aucune ambulance dans la flotte.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Accès à un véhicule hors des trois courbes depuis le sélecteur',
    (t) async {
      final data = fixture();
      data.rows('vehicles').add({'id': 5, 'label': 'Ouest'});
      await t.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Scaffold(
            body: ListView(
              children: [FleetStatistics(data: data, now: now)],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Ouest'), findsNothing);
      await t.ensureVisible(find.text('Choisir une ambulance'));
      await t.pumpAndSettle();
      await t.tap(find.text('Choisir une ambulance'));
      await t.pumpAndSettle();
      await t.tap(find.text('Ouest'));
      await t.pumpAndSettle();
      expect(find.text('Ouest · 0 h'), findsOneWidget);
      expect(find.text('Comparer'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Le dégradé change la couleur du tracé et respecte la réduction des animations',
    (t) async {
      final data = fixture();
      Future<void> show({required bool reduced}) async {
        await t.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(Brightness.light),
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Scaffold(
                body: ListView(
                  children: [FleetStatistics(data: data, now: now)],
                ),
              ),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 1300));
      }

      Future<Uint8List> frame() async {
        final plot = t.renderObject<RenderRepaintBoundary>(
          find.byKey(const ValueKey('activity-curves')),
        );
        final pixels = await t.runAsync(() async {
          final image = await plot.toImage();
          final rgba = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          return rgba!.buffer.asUint8List();
        });
        return pixels!;
      }

      await show(reduced: false);
      final first = await frame();
      await t.pump(const Duration(milliseconds: 900));
      final second = await frame();
      // Un quart de cycle décale la couleur du tracé. Les halos des
      // extrémités sont exclus en ne comptant que les pixels opaques.
      var changed = 0;
      for (int i = 0; i < first.length; i += 4) {
        if (first[i + 3] == 255 &&
            second[i + 3] == 255 &&
            first[i + 1] != second[i + 1]) {
          changed++;
        }
      }
      expect(changed, greaterThan(100));
      await show(reduced: true);
      final still = await frame();
      await t.pump(const Duration(milliseconds: 900));
      expect(listEquals(still, await frame()), isTrue);
      await t.pumpWidget(const SizedBox());
    },
  );
}
