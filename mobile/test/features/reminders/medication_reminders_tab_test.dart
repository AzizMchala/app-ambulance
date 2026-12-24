import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/reminders/data/accelerometer_snooze_service.dart';
import 'package:urgences_medicales/features/reminders/data/local_notification_service.dart';
import 'package:urgences_medicales/features/reminders/data/reminders_repository.dart';
import 'package:urgences_medicales/features/reminders/domain/medication_reminder.dart';
import 'package:urgences_medicales/features/reminders/presentation/widgets/medication_reminders_tab.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

import 'reminder_fakes.dart';

class _FakeGestures implements AccelerometerSnoozeService {
  final controller = StreamController<int>.broadcast();
  int _count = 0;

  void faceDown() => controller.add(++_count);

  @override
  Stream<int> faceDownGestures() => controller.stream;
}

String _hhmm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Rappel dont l'heure est passée depuis une minute.
MedicationReminder _due({String id = 'due', String name = 'Doliprane', bool gesture = true}) => reminder(
  id: id,
  name: name,
  time: _hhmm(DateTime.now().subtract(const Duration(minutes: 1))),
  gesture: gesture,
);

/// Rappel prévu dans six heures.
MedicationReminder _upcoming() =>
    reminder(id: 'later', name: 'Kardegic', time: _hhmm(DateTime.now().add(const Duration(hours: 6))));

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  late FakeNotifications notifications;
  late _FakeGestures gestures;

  setUp(() {
    notifications = FakeNotifications();
    gestures = _FakeGestures();
  });

  Future<void> pump(WidgetTester tester, FakeRemindersRepository repo, {Brightness brightness = Brightness.light}) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sessionControllerProvider.overrideWith(() => FakeSession(patient)),
          remindersRepositoryProvider.overrideWithValue(repo),
          localNotificationServiceProvider.overrideWithValue(notifications),
          accelerometerSnoozeServiceProvider.overrideWithValue(gestures),
        ],
        child: MaterialApp(
          theme: buildAppTheme(brightness),
          locale: const Locale('fr'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const Scaffold(body: MedicationRemindersTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('liste vide puis création d\'un rappel certains jours', (tester) async {
    final repo = FakeRemindersRepository();
    await pump(tester, repo);
    expect(find.text('Aucun rappel'), findsOneWidget);

    await tester.tap(find.text('Ajouter un rappel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.calls, isNot(contains('create')));

    await tester.enterText(find.widgetWithText(TextFormField, 'Nom du médicament'), 'Ventoline');
    await tester.enterText(find.widgetWithText(TextFormField, 'Dosage (ex. 500 mg)'), '100 µg');
    await tester.tap(find.text('Certains jours'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('Choisissez au moins un jour de la semaine.'), findsOneWidget);

    await tester.tap(find.text('Mer'));
    await tester.tap(find.text('Lun'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(repo.items.single.daysOfWeek, [1, 3]);
    expect(find.text('Ventoline'), findsOneWidget);
    expect(find.textContaining('Lun, Mer'), findsOneWidget);
    expect(notifications.permissionRequests, 1);
    expect(notifications.synced.last.single.medicationName, 'Ventoline');
  });

  testWidgets('confirmer la prise enregistre une prise et retire la notification', (tester) async {
    final repo = FakeRemindersRepository([_due()]);
    await pump(tester, repo);
    expect(find.text('À prendre'), findsOneWidget);

    await tester.tap(find.text('Confirmer la prise'));
    await tester.pumpAndSettle();

    expect(repo.items.single.takenHistory, hasLength(1));
    expect(find.text('Pris'), findsOneWidget);
    expect(find.text('Confirmer la prise'), findsNothing);
    expect(notifications.cancelled, contains('due'));
  });

  testWidgets('une prise pas encore prévue demande une vérification', (tester) async {
    final repo = FakeRemindersRepository([_upcoming()]);
    await pump(tester, repo);
    expect(find.text('Reporter 10 min'), findsNothing);

    await tester.tap(find.text('Confirmer la prise'));
    await tester.pumpAndSettle();
    expect(find.textContaining('sonnera quand même'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(repo.calls, isNot(contains('confirm')));
  });

  testWidgets('le bouton reporte sans capteur et sans marquer comme pris', (tester) async {
    final repo = FakeRemindersRepository([_due(gesture: false)]);
    await pump(tester, repo);
    await tester.tap(find.text('Reporter 10 min'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Reporté à'), findsOneWidget);
    expect(repo.items.single.lastTakenAt, isNull);
    expect(notifications.synced.last.single.snoozedUntil, isNotNull);
  });

  testWidgets('le geste reporte seulement les prises attendues et ne confirme jamais', (tester) async {
    final repo = FakeRemindersRepository([
      _due(),
      _due(id: 'no-gesture', name: 'Atorvastatine', gesture: false),
      _upcoming(),
    ]);
    await pump(tester, repo);

    gestures.faceDown();
    await tester.pumpAndSettle();

    expect(repo.calls.where((c) => c == 'snooze'), hasLength(1));
    expect(repo.calls, isNot(contains('confirm')));
    final byId = {for (final r in repo.items) r.id: r};
    expect(byId['due']!.snoozedUntil, isNotNull);
    expect(byId['no-gesture']!.snoozedUntil, isNull);
    expect(byId['later']!.snoozedUntil, isNull);
    expect(repo.items.every((r) => r.lastTakenAt == null), isTrue);
    // Plus aucune prise concernée : le capteur n'est plus lu.
    expect(gestures.controller.hasListener, isFalse);
  });

  testWidgets('le capteur reste éteint si aucune prise n\'est attendue', (tester) async {
    await pump(tester, FakeRemindersRepository([_upcoming(), _due(gesture: false)]));
    expect(gestures.controller.hasListener, isFalse);
  });

  testWidgets('pause, modification et suppression', (tester) async {
    final repo = FakeRemindersRepository([_due()]);
    await pump(tester, repo);

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(repo.items.single.isActive, isFalse);
    expect(find.text('En pause'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Dosage (ex. 500 mg)'), '1 g');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.items.single.dosage, '1 g');
    expect(repo.items.single.isActive, isFalse);

    await tester.tap(find.byIcon(Icons.more_vert_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(repo.items, isEmpty);
    expect(notifications.synced.last, isEmpty);
  });

  testWidgets('une panne réseau est affichée et ne change rien', (tester) async {
    final repo = FakeRemindersRepository([_due()]);
    await pump(tester, repo);
    repo.failure = const NetworkFailure();
    await tester.tap(find.text('Confirmer la prise'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Pas de connexion au serveur'), findsOneWidget);
    expect(find.text('À prendre'), findsOneWidget);
  });

  testWidgets('prévient quand les notifications sont refusées ou impossibles', (tester) async {
    notifications
      ..enabled = false
      ..grantOnRequest = true;
    await pump(tester, FakeRemindersRepository([_due()]));
    expect(find.text('Notifications désactivées'), findsOneWidget);
    await tester.tap(find.text('Activer les notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Notifications désactivées'), findsNothing);

    notifications.failing = true;
    await tester.tap(find.text('Reporter 10 min'));
    await tester.pumpAndSettle();
    expect(find.textContaining('n\'ont pas pu être programmés'), findsOneWidget);
    expect(find.textContaining('Reporté à'), findsOneWidget);
  });

  testWidgets('s\'affiche en mode sombre sans débordement', (tester) async {
    await pump(tester, FakeRemindersRepository([_due(), _upcoming()]), brightness: Brightness.dark);
    expect(tester.takeException(), isNull);
    expect(find.text('1 prise à confirmer'), findsOneWidget);
  });

  testWidgets('crée un traitement de 5 jours avec le bon dernier jour', (tester) async {
    final repo = FakeRemindersRepository();
    await pump(tester, repo);
    await tester.tap(find.text('Ajouter un rappel'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Nom du médicament'), 'Amoxicilline');
    await tester.enterText(find.widgetWithText(TextFormField, 'Dosage (ex. 500 mg)'), '1 g');
    await tester.tap(find.text('Durée limitée'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Nombre de jours'), '0');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('Entre 1 et 365 jours.'), findsOneWidget);
    expect(repo.calls, isNot(contains('create')));

    await tester.tap(find.text('5 j'));
    await tester.pumpAndSettle();
    expect(find.textContaining('prises à venir : 5'), findsOneWidget);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    final created = repo.items.single;
    expect(created.totalDays, 5);
    expect(created.dosesFrom(DateTime.now()), hasLength(5));
  });

  testWidgets('affiche l\'avancement, puis prolonge un traitement terminé', (tester) async {
    final now = DateTime.now();
    final repo = FakeRemindersRepository([
      reminder(id: 'running', name: 'Augmentin', start: addDays(now, -2), end: addDays(now, 4)),
      reminder(id: 'over', name: 'Amoxicilline', start: addDays(now, -9), end: addDays(now, -3)),
    ]);
    await pump(tester, repo);
    expect(find.textContaining('Jour 3 sur 7'), findsOneWidget);
    expect(find.text('Terminé'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);

    await tester.tap(find.text('Prolonger'));
    await tester.pumpAndSettle();
    expect(find.textContaining('votre médecin'), findsOneWidget);
    await tester.tap(find.text('Prolonger').last);
    await tester.pumpAndSettle();

    expect(repo.calls, contains('update'));
    expect(repo.calls, isNot(contains('confirm')));
    expect(repo.items.firstWhere((r) => r.id == 'over').dosesFrom(now), hasLength(3));
    expect(find.text('Terminé'), findsNothing);
  });
}
