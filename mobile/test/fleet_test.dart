import 'package:urgences_medicales/core/utils/formatters.dart';
import 'dart:async';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/fleet_demo.dart' show MemoryFleet;
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/app/theme/app_colors.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'dart:ui' as ui;
import 'package:urgences_medicales/features/ambulance_fleet/fleet_visuals.dart';
import 'package:urgences_medicales/features/ambulance_fleet/coverage.dart';
import 'package:urgences_medicales/features/ambulance_fleet/ambulance_image.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:urgences_medicales/features/ambulance_fleet/compass.dart';
import 'package:urgences_medicales/features/ambulance_fleet/fleet_screen.dart';
import 'package:urgences_medicales/features/ambulance_fleet/repository.dart';

void main() {
  test('Les anciens messages masquent les références internes uniquement', () {
    expect(
      Formatters.sosMessage('Mission #2 annulée, SOS #41 au 15 rue Tunis'),
      'Mission annulée, SOS au 15 rue Tunis',
    );
  });

  Widget reducedMotion(BuildContext context, Widget? child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: child!,
  );

  Future<void> showFleet(
    WidgetTester t,
    MemoryFleet fake,
    String page, {
    bool animate = false,
  }) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fleetRepository.overrideWithValue(fake),
          fleetData.overrideWith((ref) => fake.read()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: animate ? null : reducedMotion,
          home: FleetScreen(page, null),
        ),
      ),
    );
    if (animate) {
      await t.pump();
      await t.pump(const Duration(seconds: 2));
    } else {
      await t.pumpAndSettle();
    }
  }

  for (final page in ['profiles', 'missions']) {
    testWidgets('Le pouls reste animé après actualisation sur $page', (
      t,
    ) async {
      await showFleet(t, MemoryFleet(), page, animate: true);
      await t.pump(const Duration(seconds: 15));
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      expect(t.widget<FleetBanner>(find.byType(FleetBanner)).animate, isTrue);
      expect(t.binding.transientCallbackCount, greaterThan(0));
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(t.binding.transientCallbackCount, 0);
    });
  }

  testWidgets(
    'Supprimer une équipe affectée conserve le véhicule et son conducteur',
    (t) async {
      final fake = MemoryFleet();
      final team = await fake.send('team', {
        'name': 'Nord',
        'members': <Item>[
          {'name': 'Ali', 'specialty': 'Médecin'},
        ],
      });
      await fake.send('assign', {
        'id': 1,
        'version': 0,
        'userId': 2,
        'teamId': team,
      });
      await showFleet(t, fake, 'profiles');
      await t.tap(find.byTooltip('Supprimer l’équipe'));
      await t.pumpAndSettle();
      expect(find.textContaining('détachée de Unité Tunis'), findsOneWidget);
      await t.tap(find.text('Supprimer définitivement'));
      await t.pumpAndSettle();
      expect(fake.state.rows('teams'), isEmpty);
      final vehicle = fake.state.rows('vehicles').single;
      expect(vehicle['team_id'], isNull);
      expect(vehicle['paramedic_user_id'], 2);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'SOS réouvert séparé de la mission annulée et choix du véhicule',
    (t) async {
      final fake = MemoryFleet();
      fake.state.rows('missions').add({
        'id': 2,
        'sos_request_id': 1,
        'ambulance_id': 1,
        'status': 'CANCELLED',
        'assigned_at': '2026-12-19T19:08:00Z',
        'completed_at': '2026-12-19T20:00:00Z',
      });
      await showFleet(t, fake, 'missions');
      expect(find.text('Demande SOS'), findsOneWidget);
      expect(find.text('Annulée'), findsNothing);
      await t.tap(find.text('Historique · 1'));
      await t.pumpAndSettle();
      expect(find.text('Annulée'), findsOneWidget);
      expect(find.textContaining('#'), findsNothing);
      expect(find.textContaining('Annulée le'), findsOneWidget);
      await t.tap(find.text('À affecter · 1'));
      await t.pumpAndSettle();
      await t.tap(find.text('Choisir une ambulance'));
      await t.pumpAndSettle();
      await t.tap(find.text('Unité Tunis · DEMO-1'));
      await t.pumpAndSettle();
      expect(find.text('Affecter Unité Tunis à ce SOS ?'), findsOneWidget);
      expect(find.textContaining('#'), findsNothing);
      expect(fake.state.rows('vehicles').single['status'], 'AVAILABLE');
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Voir la flotte pendant une actualisation', (t) async {
    final fake = MemoryFleet();
    fake.state.rows('profiles').clear();
    fake.state.rows('vehicles').clear();
    final next = Completer<Item>();
    var reads = 0;
    final router = GoRouter(
      initialLocation: '/fleet/profiles',
      routes: fleetRoutes,
    );
    addTearDown(router.dispose);
    await t.runAsync(preloadTunisiaMap);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fleetRepository.overrideWithValue(fake),
          fleetData.overrideWith(
            (ref) => reads++ == 0 ? fake.read() : next.future,
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: buildAppTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await t.pumpAndSettle();
    final button = find.text('Voir la flotte');
    await Scrollable.ensureVisible(t.element(button), alignment: .5);
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 15));
    await t.pump();
    expect(reads, 2);
    await t.tap(button);
    next.complete(fake.state);
    await t.pumpAndSettle();
    expect(find.text('Parc ambulancier'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('assign free driver and preserve medical team', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final fake = MemoryFleet();
    final id = await fake.send('team', {
      'name': 'Nord',
      'members': <Item>[
        {'name': 'Leila', 'specialty': 'Chirurgien'},
      ],
    });
    await fake.send('assign', {
      'id': 1,
      'version': 0,
      'userId': null,
      'teamId': id,
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fleetRepository.overrideWithValue(fake),
          fleetData.overrideWith((ref) => fake.read()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FleetScreen('vehicle', 1),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 650));
    await t.pump();
    Future<void> tapLabel(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      await t.pump();
      await t.tap(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      await t.pump();
    }

    await tapLabel('Ambulanciers');
    await tapLabel('Ambulancier');
    await tapLabel('Agent démo');
    await tapLabel('Enregistrer');
    expect(ready(fake.state.rows('vehicles').single), isTrue);
    expect(fake.state.rows('vehicles').single['team_id'], id);
    await t.drag(find.byType(ListView).first, const Offset(0, 700));
    await t.pump(const Duration(milliseconds: 650));
    await t.pump();
    expect(find.text('Disponible'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('assign medical team on a narrow screen', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final fake = MemoryFleet();
    final id = await fake.send('team', {
      'name': 'Nord',
      'members': <Item>[
        {'name': 'Leila', 'specialty': 'Chirurgien'},
      ],
    });
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fleetRepository.overrideWithValue(fake),
          fleetData.overrideWith((ref) => fake.read()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FleetScreen('vehicle', 1),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 650));
    await t.pump();
    Future<void> tapLabel(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      await t.pump();
      await t.tap(f);
      await t.pump();
      await t.pump(const Duration(milliseconds: 650));
      await t.pump();
    }

    await tapLabel('Aucune équipe affectée');
    await tapLabel('Sans équipe');
    await tapLabel('Nord · 1 pers.');
    await tapLabel('Enregistrer');
    expect(fake.state.rows('vehicles').single['team_id'], id);
    expect(find.text('Leila · Chirurgien'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('medical team creation on a narrow screen', (t) async {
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
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: reducedMotion,
          home: const FleetScreen('profiles', null),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tapLabel(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    expect(fake.state.rows('accounts'), isNotEmpty);
    expect(find.text('Créer un profil'), findsNothing);
    await tapLabel('Créer une équipe');
    await t.enterText(find.byType(TextFormField).first, 'Urgences Nord');
    await t.enterText(find.byType(TextFormField).last, 'Nour');
    await tapLabel('Ajouter un membre');
    await t.enterText(find.byType(TextFormField).last, 'Ali');
    final role = find.byType(DropdownButtonFormField<String>).last;
    await t.ensureVisible(role);
    await t.tap(role);
    await t.pumpAndSettle();
    await t.tap(find.text('Médecin').last);
    await t.pumpAndSettle();
    await tapLabel('Enregistrer');
    expect(fake.state.rows('teams').single.rows('members'), hasLength(2));
    expect(find.text('Ali · Médecin'), findsOneWidget);
    await tapLabel('2 membres');
    expect(find.text('Ali · Médecin'), findsNothing);
    await tapLabel('2 membres');
    expect(find.text('Ali · Médecin'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('driver management on a narrow screen', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final fake = MemoryFleet();
    fake.state.rows('profiles').clear();
    fake.state.rows('vehicles').clear();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          fleetRepository.overrideWithValue(fake),
          fleetData.overrideWith((ref) => fake.read()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: reducedMotion,
          home: const FleetScreen('profiles', null),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tapLabel(String label) async {
      final f = find.text(label);
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          f,
          180,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await Scrollable.ensureVisible(t.element(f), alignment: 0.5);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tapLabel('Ajouter un ambulancier');
    await t.enterText(find.byType(TextFormField).first, 'Nour');
    await t.enterText(find.byType(TextFormField).at(1), 'D-101');
    expect(find.byType(TextFormField), findsNWidgets(2));
    await tapLabel('Approuver et ajouter');
    expect(find.text('Choix obligatoire'), findsOneWidget);
    await tapLabel('Grade');
    await tapLabel('Supérieur');
    await tapLabel('Approuver et ajouter');
    expect(fake.state.rows('profiles').single['qualification'], 'Supérieur');
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    expect(find.text('Nour'), findsOneWidget);
    expect(find.text('Disponible'), findsNWidgets(2));
    final pencil = find.byTooltip('Modifier');
    await Scrollable.ensureVisible(t.element(pencil), alignment: 0.5);
    await t.pumpAndSettle();
    await t.tap(pencil);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Nour B');
    await tapLabel('Supérieur');
    await tapLabel('Moyen');
    await tapLabel('Enregistrer');
    await t.pump(const Duration(seconds: 4));
    await t.pumpAndSettle();
    expect(find.text('Nour B'), findsOneWidget);
    expect(find.text('Grade · Moyen'), findsOneWidget);
    await tapLabel('Supprimer');
    await tapLabel('Supprimer définitivement');
    expect(fake.state.rows('profiles'), isEmpty);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('team actions on a narrow screen', (t) async {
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
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: reducedMotion,
          home: const FleetScreen('profiles', null),
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tapLabel(String label) async {
      final f = find.text(label);
      if (f.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          f,
          180,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await Scrollable.ensureVisible(t.element(f), alignment: 0.5);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tapLabel('Refuser');
    await tapLabel('Confirmer le refus');
    expect(find.text('Champ requis'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), 'Dossier incomplet');
    await tapLabel('Confirmer le refus');
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.textContaining('Dossier incomplet'), findsOneWidget);
    expect(fake.state.rows('vehicles').first['paramedic_user_id'], isNull);
    await tapLabel('Supprimer');
    await tapLabel('Conserver');
    expect(fake.state.rows('profiles'), hasLength(1));
    await tapLabel('Supprimer');
    await tapLabel('Supprimer définitivement');
    expect(fake.state.rows('profiles'), isEmpty);
    expect(find.text('Aucun ambulancier'), findsOneWidget);
    expect(fake.state.rows('accounts').any((a) => a['id'] == 2), isTrue);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Hors service se distingue de la maintenance sur les quatre modèles',
    (t) async {
      for (final style in bodyStyles.keys) {
        final vehicle = <String, dynamic>{
          'label': 'test',
          'plate_number': 'TEST',
          'body_style': style,
          'vehicle_type': 'BASIC',
          'governorate': 'Bizerte',
          'status': 'OUT_OF_SERVICE',
        };
        await t.pumpWidget(
          MaterialApp(home: Scaffold(body: VehicleBanner(vehicle))),
        );
        await t.pump(const Duration(seconds: 3));
        expect(find.text('DÉPART BLOQUÉ'), findsOneWidget);
        expect(find.text('Hors service'), findsOneWidget);
        expect(t.widget<FleetBanner>(find.byType(FleetBanner)).offline, isTrue);
        expect(
          t.widget<AmbulanceImage>(find.byType(AmbulanceImage)).bodyStyle,
          style,
        );
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VehicleBanner({...vehicle, 'status': 'MAINTENANCE'}),
            ),
          ),
        );
        expect(find.text('DÉPART BLOQUÉ'), findsNothing);
        expect(find.text('En maintenance'), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Le tracé continue après plusieurs cycles et s’arrête au démontage',
    (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: RepaintBoundary(
              key: ValueKey('pulse'),
              child: FleetBanner(child: SizedBox(width: 380, height: 140)),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 5100));
      expect(t.binding.transientCallbackCount, greaterThan(0));
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('pulse')),
      );
      Future<List<int>> frame() async {
        final pixels = await t.runAsync(() async {
          final image = await boundary.toImage();
          final data = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          image.dispose();
          return data!.buffer.asUint8List();
        });
        return pixels!;
      }

      final first = await frame();
      await t.pump(const Duration(milliseconds: 550));
      final next = await frame();
      expect(next, isNot(orderedEquals(first)));
      expect(
        next.indexed.where((p) => p.$1 % 4 == 1 && p.$2 > 130).length,
        greaterThan(30),
      );
      await t.pumpWidget(const SizedBox());
      await t.pump();
      expect(t.binding.transientCallbackCount, 0);
    },
  );
  testWidgets('Services du véhicule sur petit écran', (t) async {
    t.view.physicalSize = const Size(320, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final fake = MemoryFleet();
    fake.state.rows('equipment').add({
      'id': 91,
      'ambulance_id': 1,
      'quantity': 2,
      'operational': 1,
      'name': 'Kit',
    });
    fake.state.rows('slots').add({
      'id': 92,
      'ambulance_id': 1,
      'start_at': '2020-03-02T10:00:00Z',
      'end_at': '2020-03-03T10:00:00Z',
    });
    for (final entry in {
      'equipment': 'Kit',
      'slots': 'Terminé',
      'availability': 'Prête à intervenir',
    }.entries) {
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            fleetData.overrideWith((ref) => fake.read()),
            fleetRepository.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: FleetScreen(entry.key, 1),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      if (entry.key == 'availability') {
        final button = find.text('Mettre en maintenance');
        await t.ensureVisible(button);
        await t.pumpAndSettle();
        await t.tap(button);
        await t.pumpAndSettle();
        await t.tap(find.text('Confirmer'));
        await t.pumpAndSettle();
        expect(find.text('Champ requis'), findsOneWidget);
        await t.enterText(find.byType(TextFormField), 'Freins');
        await t.tap(find.text('Confirmer'));
        await t.pumpAndSettle();
        expect(find.text('Freins'), findsOneWidget);
        expect(find.text('En maintenance'), findsOneWidget);
        expect(coverage(fake.state.rows('vehicles'))['Tunis'], 0);
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        final restore = find.text('Remettre en service');
        await t.ensureVisible(restore);
        await t.pumpAndSettle();
        await t.tap(restore);
        await t.pumpAndSettle();
        await t.tap(find.text('Confirmer'));
        await t.pumpAndSettle();
        expect(coverage(fake.state.rows('vehicles'))['Tunis'], 1);
      }

      await t.pumpWidget(const SizedBox());
    }
  });
  testWidgets('Aucun agent libre, créer et affecter un profil', (t) async {
    final fake = MemoryFleet();
    final teamId = await fake.send('team', {
      'name': 'test',
      'members': <Item>[
        {'name': 'Nour', 'specialty': 'Infirmier'},
      ],
    });
    await fake.send('assign', {
      'id': 1,
      'version': 0,
      'userId': null,
      'teamId': teamId,
    });
    fake.state.rows('profiles').clear();
    await t.pumpWidget(
      ProviderScope(
        overrides: [fleetRepository.overrideWithValue(fake)],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const FleetScreen('vehicle', 1),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('À affecter'), findsNothing);
    expect(find.text('À compléter'), findsNothing);
    expect(find.text('Ambulancier'), findsNothing);
    expect(find.text('Départ bloqué'), findsOneWidget);
    expect(ready(fake.state.rows('vehicles').single), isFalse);
    await t.ensureVisible(find.text('Équipe · test'));
    await t.tap(find.text('Équipe · test'));
    await t.pumpAndSettle();
    expect(find.textContaining('Aucun ambulancier approuvé'), findsOneWidget);
    expect(find.text('Sans agent'), findsNothing);
    expect(find.byType(DropdownButtonFormField<Object>), findsOneWidget);
    expect(find.text('test · 1 pers.'), findsOneWidget);
    await t.tap(find.text('Ajouter un ambulancier'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).first, 'Agent Bizerte');
    await t.enterText(find.byType(TextFormField).at(1), 'BZ-001');
    await t.tap(find.text('Grade'));
    await t.pumpAndSettle();
    await t.tap(find.text('Moyen').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Approuver et affecter'));
    await t.pumpAndSettle();
    expect(find.text('Agent Bizerte'), findsOneWidget);
    expect(fake.state.rows('vehicles').single['team_id'], teamId);
    expect(ready(fake.state.rows('vehicles').single), isTrue);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Flotte mobile : sélectionner un secteur puis retirer le filtre',
    (tester) async {
      tester.view.physicalSize = const Size(360, 790);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final fake = MemoryFleet();
      await tester.runAsync(preloadTunisiaMap);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [fleetData.overrideWith((ref) => fake.read())],
          child: MaterialApp(
            theme: buildAppTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const FleetScreen('list', null),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1/24'), findsOneWidget);
      await tester.tap(find.text('Tunis'));
      await tester.pumpAndSettle();
      expect(find.text('Tunis  ·  1'), findsOneWidget);
      expect(find.text('Unité Tunis'), findsOneWidget);
      final row = find
          .ancestor(
            of: find.text('Unité Tunis'),
            matching: find.byType(Material),
          )
          .first;
      expect(tester.widget<Material>(row).color, AppColors.light.successTint);
      await tester.tap(find.text('Tout afficher'));
      await tester.pumpAndSettle();
      expect(find.text('Véhicules  ·  1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  test('Couverture par gouvernorat et disponibilité réelle', () {
    final fleet = <Item>[
      {'status': 'AVAILABLE', 'governorate': 'Tunis', 'paramedic_user_id': 1},
      {'status': 'AVAILABLE', 'governorate': 'Tunis', 'paramedic_user_id': 2},
      {'status': 'ASSIGNED', 'governorate': 'Sfax', 'paramedic_user_id': 3},
      {
        'status': 'AVAILABLE',
        'governorate': 'Sousse',
        'paramedic_user_id': null,
      },
      {
        'status': 'OUT_OF_SERVICE',
        'governorate': 'Béja',
        'paramedic_user_id': 4,
      },
    ];
    expect(coverage(fleet), hasLength(24));
    expect(coverage(fleet)['Tunis'], 2);
    expect(coverage(fleet).values.where((n) => n > 0), hasLength(1));
    fleet[0]['status'] = 'ASSIGNED';
    expect(coverage(fleet)['Tunis'], 1);
  });
  test('Simulation : réservation, double affectation et annulation', () async {
    final repo = MemoryFleet();
    final mid = await repo.send('reserve', {'id': 1, 'version': 0, 'sosId': 1});
    expect((await repo.read()).rows('requests'), isEmpty);
    await expectLater(
      repo.send('reserve', {'id': 1, 'version': 1, 'sosId': 1}),
      throwsStateError,
    );
    await repo.send('advance', {
      'id': mid,
      'version': 0,
      'status': 'CANCELLED',
    });
    expect((await repo.read()).rows('requests'), hasLength(1));
    expect((await repo.read()).rows('vehicles').first['status'], 'AVAILABLE');
  });
  test('Champ à plat et passage par le nord', () {
    expect(heading((x: 0.0, y: 25.0, z: 15.0)), 0);
    expect(heading((x: -25.0, y: 0.0, z: 15.0)), 90);
    expect(smooth(359, 1), closeTo(359.44, 0.01));
    expect(smooth(1, 359), closeTo(0.56, 0.01));
  });
  testWidgets('Création réservée à l’administration, saisie obligatoire', (
    tester,
  ) async {
    final fake = MemoryFleet();
    fake.state.rows('vehicles').clear();
    await tester.runAsync(preloadTunisiaMap);
    await tester.pumpWidget(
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
          home: const FleetScreen('list', null),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Monastir'), findsOneWidget);
    await tester.tap(find.text('Monastir'));
    await tester.pumpAndSettle();
    expect(find.text('Monastir  ·  0'), findsOneWidget);
    await tester.tap(find.text('Ambulance'));
    await tester.pumpAndSettle();
    expect(find.byType(AmbulanceImage), findsOneWidget);
    expect(find.text('Sans agent'), findsNothing);
    expect(find.text('Ambulancier (facultatif)'), findsOneWidget);
    for (final style in bodyStyles.entries) {
      await tester.tap(find.text(style.value));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AmbulanceImage>(find.byType(AmbulanceImage)).bodyStyle,
        style.key,
      );
    }
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('Champ requis'), findsNWidgets(2));
    expect(fake.state.rows('vehicles'), isEmpty);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(find.text('Enregistrer'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
