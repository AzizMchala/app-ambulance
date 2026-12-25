import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/core/theme/theme_controller.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/guest_emergency_screen.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/profile/domain/patient_profile.dart';
import 'package:urgences_medicales/features/profile/domain/profile_repository.dart';
import 'package:urgences_medicales/features/profile/presentation/providers/profile_providers.dart';
import 'package:urgences_medicales/features/profile/presentation/screens/profile_screen.dart';
import 'package:urgences_medicales/features/triage/data/triage_repository.dart';
import 'package:urgences_medicales/features/triage/data/voice_speech_service.dart';
import 'package:urgences_medicales/features/triage/domain/voice_triage_result.dart';
import 'package:urgences_medicales/features/triage/presentation/voice_triage_screen.dart';
import 'package:urgences_medicales/core/services/location_service.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';
import 'package:urgences_medicales/features/notifications/presentation/providers/notification_providers.dart';
import 'package:urgences_medicales/features/reminders/data/local_notification_service.dart';
import 'package:urgences_medicales/features/reminders/data/reminders_repository.dart';
import 'package:urgences_medicales/features/reminders/presentation/widgets/medication_reminders_tab.dart';
import 'package:urgences_medicales/features/sos/presentation/providers/sos_providers.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

import '../../support/fake_appointment_repository.dart';
import '../../support/fake_notification_repository.dart';
import '../../support/fakes.dart' show FakeLocationService, FakeSosRepository;
import '../appointments/appointment_domain_test.dart' show FakeAppointmentRemoteDataSource;
import '../notifications/notification_test.dart' show FakeNotificationRemoteDataSource;
import '../reminders/reminder_fakes.dart' show FakeNotifications, FakeRemindersRepository;

class _FakeSpeechService implements VoiceSpeechService {
  bool started = false;
  void Function(String words, bool isFinal)? _onResult;
  void Function(String status)? _onStatus;

  @override
  Future<bool> initialize({
    void Function(String status)? onStatus,
    void Function(String error)? onError,
  }) async {
    _onStatus = onStatus;
    return true;
  }

  void emitStatus(String status) => _onStatus?.call(status);

  @override
  Future<void> startListening({
    required void Function(String words, bool isFinal) onResult,
    void Function(double level)? onSoundLevel,
  }) async {
    started = true;
    _onResult = onResult;
    onSoundLevel?.call(6.5);
  }

  void emitSpeech(String text, {bool isFinal = false}) {
    _onResult?.call(text, isFinal);
  }

  @override
  Future<void> stopListening() async {
    started = false;
  }

  @override
  Future<void> cancel() async {
    started = false;
  }
}

class _FakeTriageRepository extends TriageRepository {
  _FakeTriageRepository() : super(Dio());

  String? lastTranscript;

  @override
  Future<VoiceTriageResult> analyzeVoiceEmergency(String transcript) async {
    lastTranscript = transcript;
    final local = VoiceTriageLocalFallback.analyze(transcript);
    return VoiceTriageResult(
      id: 'triage-1',
      transcript: local.transcript,
      severity: local.severity,
      severityLabel: local.severityLabel,
      symptoms: local.symptoms,
      estimatedAge: local.estimatedAge,
      patientHint: local.patientHint,
      location: local.location,
      dispatchUnit: local.dispatchUnit,
      suspectedCondition: local.suspectedCondition,
      immediateInstructions: local.immediateInstructions,
      regulatorBrief: local.regulatorBrief,
      aiEngine: 'gemini',
      etaMinutes: 5,
      dispatchedAt: local.dispatchedAt,
      isOfflineFallback: false,
    );
  }
}

Widget _wrapScreen(Widget child, {List<dynamic> overrides = const []}) {
  return ProviderScope(
    overrides: overrides.cast(),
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
      home: child,
    ),
  );
}

class _MockSession extends SessionController {
  @override
  Future<AuthUser?> build() async => const AuthUser(
    id: 'u1',
    fullName: 'Elyes Ben Moussa',
    email: 'elyes@test.tn',
    role: 'PATIENT',
  );
}

class _MockProfileRepo implements ProfileRepository {
  @override
  Future<PatientProfile> getProfile() async => PatientProfile(
    id: 'u1',
    fullName: 'Elyes Ben Moussa',
    email: 'elyes@test.tn',
    bloodType: BloodType.oPos,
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

class _NotFoundHttpAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '{"status":404,"code":"NOT_FOUND","message":"Ressource introuvable."}',
      404,
      headers: {Headers.contentTypeHeader: [Headers.jsonContentType]},
    );
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  test('TriageRepository gère 404 sans afficher Élément introuvable grâce au repli clinique', () async {
    final dio = Dio()..httpClientAdapter = _NotFoundHttpAdapter();
    final repo = TriageRepository(dio);
    final result = await repo.analyzeVoiceEmergency(
      'Mon père a une douleur dans la poitrine et respire mal, on est avenue Habib Bourguiba',
    );
    expect(result.severity, TriageSeverity.p0Vital);
    expect(result.isOfflineFallback, isTrue);
    expect(result.immediateInstructions, contains('Ambulance demandée'));
  });
  test('VoiceTriageLocalFallback détecte P0 Vital et extrait les 3 consignes pour la phrase cible', () {
    final result = VoiceTriageLocalFallback.analyze(
      'Mon père a une douleur dans la poitrine et respire mal, on est avenue Habib Bourguiba',
    );

    expect(result.severity, TriageSeverity.p0Vital);
    expect(result.severityLabel, 'P0 Vital');
    expect(result.symptoms, containsAll(['Douleur thoracique', 'Détresse respiratoire']));
    expect(result.dispatchUnit, 'Ambulance réanimatrice (SMUR)');
    expect(result.location, contains('Habib Bourguiba'));
    expect(result.immediateInstructions, [
      'Ambulance demandée',
      'Restez avec lui',
      'Ne lui donnez rien à boire',
    ]);
    expect(result.regulatorBrief, contains('P0 VITAL'));
  });

  testWidgets('GuestEmergencyScreen affiche le bouton micro et ouvre VoiceTriageScreen', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_wrapScreen(const GuestEmergencyScreen()));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text("Décrire l'urgence à la voix"), findsOneWidget);
    await tester.tap(find.text("Décrire l'urgence à la voix"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Triage Vocal IA'), findsOneWidget);
  });

  testWidgets('VoiceTriageScreen écoute au micro, analyse et affiche les 3 consignes + fiche SAMU', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final speech = _FakeSpeechService();
    final repo = _FakeTriageRepository();

    await tester.pumpWidget(
      _wrapScreen(
        const VoiceTriageScreen(),
        overrides: [
          voiceSpeechServiceProvider.overrideWithValue(speech),
          triageRepositoryProvider.overrideWithValue(repo),
        ],
      ),
    );
    await tester.pump();

    // Démarre l'écoute micro.
    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump();
    expect(speech.started, isTrue);

    // Simule la reconnaissance vocale finale de l'exemple.
    speech.emitSpeech(
      'Mon père a une douleur dans la poitrine et respire mal, on est avenue Habib Bourguiba',
      isFinal: true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));

    expect(repo.lastTranscript, contains('Habib Bourguiba'));
    expect(find.text('Fiche transmise au régulateur SAMU'), findsOneWidget);
    expect(find.text('P0 Vital'), findsOneWidget);
    expect(find.text('Ambulance demandée'), findsOneWidget);
    expect(find.text('Restez avec lui'), findsOneWidget);
    expect(find.text('Ne lui donnez rien à boire'), findsOneWidget);
    expect(find.text('Ambulance réanimatrice (SMUR)'), findsOneWidget);
    expect(find.text('Appeler le 190 (SAMU) — Fiche envoyée'), findsOneWidget);
  });

  testWidgets('VoiceTriageScreen analyse automatiquement même si Android envoie notListening avant isFinal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final speech = _FakeSpeechService();
    final repo = _FakeTriageRepository();

    await tester.pumpWidget(
      _wrapScreen(
        const VoiceTriageScreen(),
        overrides: [
          voiceSpeechServiceProvider.overrideWithValue(speech),
          triageRepositoryProvider.overrideWithValue(repo),
        ],
      ),
    );
    await tester.pump();

    await tester.tap(find.byIcon(Icons.mic_rounded));
    await tester.pump();

    // Android 10 (Samsung A20) envoie souvent notListening avant le résultat final.
    speech.emitSpeech('Douleur poitrine avenue Habib Bourguiba', isFinal: false);
    speech.emitStatus('notListening');
    await tester.pump();
    speech.emitSpeech('Douleur poitrine avenue Habib Bourguiba', isFinal: true);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 400));

    expect(repo.lastTranscript, contains('Habib Bourguiba'));
    expect(find.text('Fiche transmise au régulateur SAMU'), findsOneWidget);
  });

  testWidgets('Barre de navigation basse (SOS, Historique, Rendez-vous, Rappels) et mode sombre fonctionnent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionControllerProvider.overrideWith(_MockSession.new),
          profileRepositoryProvider.overrideWithValue(_MockProfileRepo()),
          triageRepositoryProvider.overrideWithValue(_FakeTriageRepository()),
          sosRepositoryProvider.overrideWithValue(FakeSosRepository()),
          locationServiceProvider.overrideWithValue(FakeLocationService(serviceEnabled: false)),
          appointmentRepositoryProvider.overrideWithValue(FakeAppointmentRepository(FakeAppointmentRemoteDataSource())),
          notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository(FakeNotificationRemoteDataSource())),
          remindersRepositoryProvider.overrideWithValue(FakeRemindersRepository()),
          localNotificationServiceProvider.overrideWithValue(FakeNotifications()),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            themeMode: ref.watch(themeModeProvider),
            theme: buildAppTheme(Brightness.light),
            darkTheme: buildAppTheme(Brightness.dark),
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
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SOS'), findsWidgets);
    expect(find.text('Historique'), findsOneWidget);
    expect(find.text('Rendez-vous'), findsOneWidget);
    expect(find.text('Rappels'), findsOneWidget);

    // Bascule en mode sombre.
    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);

    // Bouton « Historique des vocales » présent dans l'onglet SOS.
    final voiceHistoryBtn = find.text('Historique des vocales');
    expect(voiceHistoryBtn, findsOneWidget);
    await tester.ensureVisible(voiceHistoryBtn);
    await tester.pumpAndSettle();
    await tester.tap(voiceHistoryBtn);
    await tester.pumpAndSettle();
    expect(find.text('Historique des urgences'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    // Onglet Historique (E2).
    await tester.tap(find.text('Historique'));
    await tester.pumpAndSettle();
    expect(find.text('SOS et historique'), findsOneWidget);
    expect(find.text('Prévenir l’hôpital'), findsOneWidget);

    // Onglet Rendez-vous (E4).
    await tester.tap(find.text('Rendez-vous'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Mes rendez-vous'), findsOneWidget);

    // Onglet Rappels (E5).
    await tester.tap(find.text('Rappels'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(MedicationRemindersTab), findsOneWidget);
  });
}
