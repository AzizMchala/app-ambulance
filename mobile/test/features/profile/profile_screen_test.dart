import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/router/app_router.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/profile/domain/patient_profile.dart';
import 'package:urgences_medicales/features/profile/domain/profile_repository.dart';
import 'package:urgences_medicales/features/profile/presentation/providers/profile_providers.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

class _FakeSession extends SessionController {
  _FakeSession(this._user);
  final AuthUser? _user;

  @override
  Future<AuthUser?> build() async => _user;
}

class _FakeProfileRepository implements ProfileRepository {
  _FakeProfileRepository({PatientProfile? initialProfile, List<EmergencyContact>? initialContacts})
    : _profile =
          initialProfile ??
          PatientProfile(
            id: '65f1a2b3c4d5e6f708091001',
            fullName: 'Elyes Ben Moussa',
            email: 'elyes@test.tn',
            phone: '+216 22 111 222',
            dateOfBirth: DateTime(1998, 5, 14),
            gender: Gender.male,
            address: '10 Rue de Carthage',
            city: 'Tunis',
            bloodType: BloodType.oPos,
            allergies: 'Pénicilline',
            medicalNotes: 'Aucune pathologie chronique.',
            updatedAt: DateTime.now(),
          ),
      _contacts = List<EmergencyContact>.from(
        initialContacts ??
            [
              EmergencyContact(
                id: '65f1a2b3c4d5e6f708091010',
                fullName: 'Amira Ben Moussa',
                relationship: 'Mère',
                phone: '+216 22 333 444',
                isPrimary: true,
                createdAt: DateTime(2026, 1, 1),
              ),
              EmergencyContact(
                id: '65f1a2b3c4d5e6f708091011',
                fullName: 'Karim Ben Moussa',
                relationship: 'Frère',
                phone: '+216 55 888 999',
                isPrimary: false,
                createdAt: DateTime(2026, 1, 2),
              ),
            ],
      );

  PatientProfile _profile;
  final List<EmergencyContact> _contacts;
  int _nextId = 100;

  @override
  Future<PatientProfile> getProfile() async => _profile;

  @override
  Future<PatientProfile> updateProfile(UpdateProfileInput input) async {
    _profile = PatientProfile(
      id: _profile.id,
      fullName: input.fullName.trim(),
      email: _profile.email,
      phone: input.phone?.trim().isEmpty == true ? null : input.phone?.trim(),
      dateOfBirth: input.dateOfBirth,
      gender: input.gender,
      address: input.address?.trim().isEmpty == true ? null : input.address?.trim(),
      city: input.city?.trim().isEmpty == true ? null : input.city?.trim(),
      bloodType: input.bloodType,
      allergies: input.allergies?.trim().isEmpty == true ? null : input.allergies?.trim(),
      medicalNotes: input.medicalNotes?.trim().isEmpty == true ? null : input.medicalNotes?.trim(),
      updatedAt: DateTime.now(),
    );
    return _profile;
  }

  @override
  Future<List<EmergencyContact>> listContacts() async {
    final sorted = List<EmergencyContact>.from(_contacts)
      ..sort((a, b) {
        if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
        return a.createdAt.compareTo(b.createdAt);
      });
    return sorted;
  }

  @override
  Future<EmergencyContact> createContact(EmergencyContactInput input) async {
    if (input.isPrimary) {
      for (var i = 0; i < _contacts.length; i++) {
        final c = _contacts[i];
        if (c.isPrimary) {
          _contacts[i] = EmergencyContact(
            id: c.id,
            fullName: c.fullName,
            relationship: c.relationship,
            phone: c.phone,
            isPrimary: false,
            createdAt: c.createdAt,
          );
        }
      }
    }
    final created = EmergencyContact(
      id: 'contact-${_nextId++}',
      fullName: input.fullName.trim(),
      relationship: input.relationship?.trim().isEmpty == true ? null : input.relationship?.trim(),
      phone: input.phone.trim(),
      isPrimary: input.isPrimary,
      createdAt: DateTime.now(),
    );
    _contacts.add(created);
    return created;
  }

  @override
  Future<EmergencyContact> updateContact(String id, EmergencyContactInput input) async {
    if (input.isPrimary) {
      for (var i = 0; i < _contacts.length; i++) {
        final c = _contacts[i];
        if (c.id != id && c.isPrimary) {
          _contacts[i] = EmergencyContact(
            id: c.id,
            fullName: c.fullName,
            relationship: c.relationship,
            phone: c.phone,
            isPrimary: false,
            createdAt: c.createdAt,
          );
        }
      }
    }
    final idx = _contacts.indexWhere((c) => c.id == id);
    final updated = EmergencyContact(
      id: id,
      fullName: input.fullName.trim(),
      relationship: input.relationship?.trim().isEmpty == true ? null : input.relationship?.trim(),
      phone: input.phone.trim(),
      isPrimary: input.isPrimary,
      createdAt: _contacts[idx].createdAt,
    );
    _contacts[idx] = updated;
    return updated;
  }

  @override
  Future<void> deleteContact(String id) async {
    _contacts.removeWhere((c) => c.id == id);
  }
}

Widget _buildApp({AuthUser? user, _FakeProfileRepository? repo}) {
  return ProviderScope(
    retry: (_, _) => null,
    overrides: [
      sessionControllerProvider.overrideWith(() => _FakeSession(user)),
      if (repo != null) profileRepositoryProvider.overrideWithValue(repo),
    ],
    child: Consumer(
      builder: (context, ref, _) => MaterialApp.router(
        theme: buildAppTheme(Brightness.light),
        routerConfig: ref.watch(appRouterProvider),
        locale: const Locale('fr'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    ),
  );
}

void main() {
  setUpAll(() => initializeDateFormatting('fr'));

  const patient = AuthUser(
    id: '65f1a2b3c4d5e6f708091001',
    fullName: 'Elyes Ben Moussa',
    email: 'elyes@test.tn',
    role: 'PATIENT',
  );

  testWidgets('redirige vers /login quand non connecté', (tester) async {
    await tester.pumpWidget(_buildApp(user: null));
    await tester.pumpAndSettle();

    expect(find.text('Connexion'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('affiche le passeport médical et permet de modifier le groupe sanguin', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final repo = _FakeProfileRepository();
    await tester.pumpWidget(_buildApp(user: patient, repo: repo));
    await tester.pumpAndSettle();

    expect(find.text('Bonjour Elyes'), findsOneWidget);
    expect(find.text('Elyes Ben Moussa'), findsWidgets);
    expect(find.text('O+'), findsWidgets);
    expect(find.textContaining('Pénicilline'), findsWidgets);

    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();

    expect(find.text('Modifier le dossier médical'), findsOneWidget);

    await tester.ensureVisible(find.text('Enregistrer'));
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();

    expect(find.text('Profil médical enregistré.'), findsOneWidget);
  });

  testWidgets('onglet contacts : badge principal, bascule principal et suppression confirmée', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    final repo = _FakeProfileRepository();
    await tester.pumpWidget(_buildApp(user: patient, repo: repo));
    await tester.pumpAndSettle();

    final contactsTab = find.text('Contacts (2)');
    await tester.ensureVisible(contactsTab);
    await tester.pumpAndSettle();
    await tester.tap(contactsTab);
    await tester.pumpAndSettle();

    expect(find.text('Amira Ben Moussa'), findsWidgets);
    expect(find.text('Karim Ben Moussa'), findsOneWidget);
    expect(find.text('Contact principal'), findsOneWidget);

    // Bascule Karim comme principal
    await tester.scrollUntilVisible(find.text('Définir comme principal'), 250, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Définir comme principal'));
    await tester.pumpAndSettle();
    expect(find.text('Contact principal mis à jour.'), findsOneWidget);

    // Suppression avec confirmation
    final deleteFinder = find.byTooltip('Supprimer').last;
    await tester.scrollUntilVisible(deleteFinder, 250, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();
    expect(find.text('Supprimer ce contact ?'), findsOneWidget);

    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Contact supprimé.'), findsOneWidget);
    expect(find.text('Contacts (1)'), findsOneWidget);
  });
}
