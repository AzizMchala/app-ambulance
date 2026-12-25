import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/intervention_reports/data/report_repository.dart';
import 'package:urgences_medicales/features/intervention_reports/domain/intervention_report.dart';
import 'package:urgences_medicales/features/intervention_reports/presentation/screens/report_form_screen.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

class _FakeReports implements ReportRepository {
  final saved = <({String? id, Map<String, Object?> data, bool submit})>[];
  AppFailure? failure;

  @override
  Future<InterventionReport> save(String? id, Map<String, Object?> data, {required bool submit}) async {
    saved.add((id: id, data: {...data}, submit: submit));
    if (failure case final f?) throw f;
    return InterventionReport({...data, 'id': '1', 'status': submit ? 'SUBMITTED' : 'DRAFT'});
  }

  @override
  Future<List<InterventionReport>> list() async => const [];
  @override
  Future<List<ReportableMission>> pendingMissions() async => const [];
  @override
  Future<InterventionReport> get(String id) => throw UnimplementedError();
  @override
  Future<void> deleteDraft(String id) async {}
}

final _mission = ReportableMission.fromJson(const {
  'missionId': '12',
  'ambulanceId': '3',
  'ambulanceLabel': 'Ambulance 3',
  'ambulanceRegistration': '200 TN 4512',
  'callerName': 'Amine',
  'address': null,
  'departureTime': '2026-12-25T10:00:00.000Z',
  'crewMembersSummary': 'Sami Trabelsi (Infirmier)',
});

Future<void> _open(WidgetTester tester, _FakeReports repo) async {
  tester.view
    ..physicalSize = const Size(1080, 3200)
    ..devicePixelRatio = 2.4;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/form',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('Liste')),
        routes: [GoRoute(path: 'form', builder: (_, _) => ReportFormScreen(mission: _mission))],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [reportRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(
        theme: buildAppTheme(Brightness.light),
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('le brouillon reprend la mission et n’invente aucune constante', (tester) async {
    final repo = _FakeReports();
    await _open(tester, repo);
    await tester.enterText(find.widgetWithText(TextField, 'Nom du patient'), 'Leïla Ben Ali');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    final sent = repo.saved.single;
    expect(sent.id, isNull);
    expect(sent.submit, isFalse);
    expect(sent.data, containsPair('missionId', '12'));
    expect(sent.data, containsPair('patientName', 'Leïla Ben Ali'));
    expect(sent.data['heartRate'], isNull);
    expect(sent.data['bloodPressure'], isNull);
    expect(find.text('Liste'), findsOneWidget);
  });

  testWidgets('un nombre illisible bloque l’envoi et ramène à l’étape concernée', (tester) async {
    final repo = _FakeReports();
    await _open(tester, repo);
    await tester.tap(find.text('Bilan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Pouls'), 'abc');
    await tester.tap(find.text('Patient'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(repo.saved, isEmpty);
    expect(find.text('Nombre attendu'), findsOneWidget);
  });

  testWidgets('la transmission demande une confirmation et affiche les erreurs du serveur', (tester) async {
    final repo = _FakeReports()
      ..failure = const ValidationFailure({'briefDescription': 'Synthèse requise.'});
    await _open(tester, repo);
    await tester.tap(find.text('Horaires'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transmettre à l’hôpital'));
    await tester.pumpAndSettle();
    expect(repo.saved, isEmpty);
    await tester.tap(find.text('Transmettre'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.submit, isTrue);
    expect(find.text('Synthèse requise.'), findsOneWidget);
  });
}
