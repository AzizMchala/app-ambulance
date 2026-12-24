import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/theme/app_theme.dart';
import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/core/services/location_service.dart';
import 'package:urgences_medicales/core/services/notification_service.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/notifications/data/datasources/notification_remote_data_source.dart';
import 'package:urgences_medicales/features/notifications/data/models/notification_json.dart';
import 'package:urgences_medicales/features/notifications/data/repositories/notification_repository_impl.dart';
import 'package:urgences_medicales/features/notifications/domain/entities/app_notification.dart';
import 'package:urgences_medicales/features/notifications/domain/repositories/notification_repository.dart';
import 'package:urgences_medicales/features/notifications/presentation/providers/notification_providers.dart';
import 'package:urgences_medicales/features/notifications/presentation/screens/notification_center_screen.dart';
import 'package:urgences_medicales/features/sos/presentation/providers/sos_providers.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';
import 'package:urgences_medicales/shared/models/page_result.dart';

import '../appointments/appointment_domain_test.dart';
import '../../support/fakes.dart';

class FakeNotificationRemoteDataSource implements NotificationRemoteDataSource {
  @override
  Future<PageResult<AppNotification>> list({int page = 0, int size = 20}) async =>
      throw const NotFoundFailure();

  @override
  Future<int> unreadCount() async => throw const NotFoundFailure();

  @override
  Future<AppNotification> markAsRead(int notificationId) async => throw const NotFoundFailure();

  @override
  Future<void> markAllAsRead() async => throw const NotFoundFailure();
}

class FakeNotificationService implements NotificationService {
  final List<(int, String, String, DateTime)> scheduled = [];
  bool initialized = false;

  @override
  Future<void> initialize() async => initialized = true;

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> showLocalNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {}

  @override
  Future<void> scheduleAppointmentReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    scheduled.add((id, title, body, scheduledDate));
  }

  @override
  Future<void> cancelScheduledReminder(int id) async {
    scheduled.removeWhere((item) => item.$1 == id);
  }

  @override
  Future<void> cancelAllReminders() async {
    scheduled.clear();
  }
}

class _PatientSession extends SessionController {
  @override
  Future<AuthUser?> build() async =>
      const AuthUser(id: 1, fullName: 'Aziz Patient', email: 'aziz@test.tn', role: 'PATIENT');
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  late NotificationRepository repo;

  setUp(() {
    repo = NotificationRepositoryImpl(FakeNotificationRemoteDataSource(), useMockFallback: true);
  });

  group('Notification Domain & Repository', () {
    test('conversion JSON et propriétés', () {
      final json = {
        'id': 1,
        'userId': 1,
        'appointmentId': 101,
        'title': 'Rendez-vous accepté !',
        'message': 'Votre rendez-vous a été confirmé.',
        'type': 'ACCEPTED',
        'isRead': false,
        'createdAt': '2026-11-25T10:00:00.000Z',
      };

      final notif = NotificationJson.fromJson(json);
      expect(notif.id, 1);
      expect(notif.type, NotificationType.accepted);
      expect(notif.isRead, isFalse);
    });

    test('récupère la liste des notifications et le nombre de non lues', () async {
      final list = await repo.list();
      final count = await repo.unreadCount();

      expect(list.items, isNotEmpty);
      expect(count, greaterThanOrEqualTo(1));
    });

    test('marque une notification comme lue', () async {
      final updated = await repo.markAsRead(1);
      expect(updated.isRead, isTrue);

      final unreadCount = await repo.unreadCount();
      expect(unreadCount, 0);
    });
  });

  group('FakeNotificationService Local Scheduling', () {
    test('programme et annule les rappels locaux de rendez-vous', () async {
      final service = FakeNotificationService();
      await service.initialize();
      expect(service.initialized, isTrue);

      final scheduledTime = DateTime.now().add(const Duration(hours: 24));
      await service.scheduleAppointmentReminder(
        id: 201,
        title: 'Rappel RDV',
        body: 'Demain à 09:00',
        scheduledDate: scheduledTime,
      );

      expect(service.scheduled.length, 1);
      expect(service.scheduled.first.$1, 201);

      await service.cancelScheduledReminder(201);
      expect(service.scheduled, isEmpty);
    });
  });

  testWidgets('affichage du centre de notifications', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sessionControllerProvider.overrideWith(_PatientSession.new),
          notificationRepositoryProvider.overrideWithValue(repo),
          appointmentRepositoryProvider.overrideWithValue(
            AppointmentRepositoryImpl(FakeAppointmentRemoteDataSource(), useMockFallback: true),
          ),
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
          home: const NotificationCenterScreen(),
        ),
      ),
    );
    await settle(tester);

    expect(find.text('Vos notifications'), findsOneWidget);
    expect(find.text('Rendez-vous accepté !'), findsOneWidget);
    expect(find.text('Tout lire'), findsOneWidget);
  });
}
