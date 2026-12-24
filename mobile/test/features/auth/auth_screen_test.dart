import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:urgences_medicales/app/app.dart';
import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/reminders/data/local_notification_service.dart';
import 'package:urgences_medicales/features/reminders/data/reminders_repository.dart';

import '../reminders/reminder_fakes.dart';

class _LoginSession extends SessionController {
  @override
  Future<AuthUser?> build() async => null;

  @override
  Future<void> login(String email, String password) async {
    if (password != 'motdepasse123') throw const UnauthenticatedFailure(code: 'INVALID_CREDENTIALS');
    state = const AsyncData(patient);
  }

  @override
  Future<void> logout() async => state = const AsyncData(null);
}

void main() {
  testWidgets('connexion refusée, connexion réussie puis déconnexion', (tester) async {
    final notifications = FakeNotifications();
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          sessionControllerProvider.overrideWith(_LoginSession.new),
          remindersRepositoryProvider.overrideWithValue(FakeRemindersRepository()),
          localNotificationServiceProvider.overrideWithValue(notifications),
        ],
        child: const RappelsApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextFormField, 'Adresse e-mail'), 'patient@test.tn');
    await tester.enterText(find.widgetWithText(TextFormField, 'Mot de passe'), 'faux');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('E-mail ou mot de passe incorrect.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Mot de passe'), 'motdepasse123');
    await tester.tap(find.text('Se connecter'));
    await tester.pumpAndSettle();
    expect(find.text('Bonjour Patient'), findsOneWidget);
    expect(find.text('Rappels de médicaments'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.logout_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Déconnexion'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
    expect(notifications.cancelAllCalls, 1);
  });
}
