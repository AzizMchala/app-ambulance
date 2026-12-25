import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/router/app_router.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/admin/data/admin_repository.dart';
import 'package:urgences_medicales/features/admin/domain/staff_member.dart';
import 'package:urgences_medicales/features/ambulance_fleet/repository.dart';
import 'package:urgences_medicales/features/auth/domain/auth_user.dart';
import 'package:urgences_medicales/features/auth/presentation/session_controller.dart';
import 'package:urgences_medicales/features/profile/domain/patient_profile.dart';
import 'package:urgences_medicales/features/profile/domain/profile_repository.dart';
import 'package:urgences_medicales/features/profile/presentation/providers/profile_providers.dart';
import 'package:urgences_medicales/l10n/app_localizations.dart';

class _RoleSession extends SessionController {
  _RoleSession(this._user);
  final AuthUser? _user;

  @override
  Future<AuthUser?> build() async => _user;
}

class _StubProfileRepo implements ProfileRepository {
  @override
  Future<PatientProfile> getProfile() async => PatientProfile(
        id: 'p1',
        fullName: 'Sami Patient',
        email: 'sami@test.tn',
        bloodType: BloodType.aPos,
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

class _FakeAdminRepository extends AdminRepository {
  _FakeAdminRepository() : super(Dio());

  final List<StaffMember> _items = [
    const StaffMember(
      id: 'st-1',
      fullName: 'Amine Régulateur',
      email: 'amine@najdalerte.tn',
      role: 'RESPONDER',
      isActive: true,
    ),
  ];

  @override
  Future<List<StaffMember>> listStaff() async => List.of(_items);

  @override
  Future<StaffMember> createStaff({
    required String fullName,
    required String email,
    String? phone,
    required String password,
    required String role,
  }) async {
    final created = StaffMember(
      id: 'st-${_items.length + 1}',
      fullName: fullName.trim(),
      email: email.trim(),
      phone: phone?.trim(),
      role: role,
      isActive: true,
    );
    _items.insert(0, created);
    return created;
  }

  @override
  Future<StaffMember> setStaffActive(String id, bool isActive) async {
    final idx = _items.indexWhere((e) => e.id == id);
    final old = _items[idx];
    final updated = StaffMember(
      id: old.id,
      fullName: old.fullName,
      email: old.email,
      phone: old.phone,
      role: old.role,
      isActive: isActive,
    );
    _items[idx] = updated;
    return updated;
  }
}

class _EmptyFleet implements FleetRepository {
  @override
  Future<Item> read() async => {
    'admin': false,
    'dispatcher': false,
    for (final key in ['vehicles', 'profiles', 'missions', 'teams', 'requests', 'equipment', 'slots']) key: <dynamic>[],
  };

  @override
  Future<int> send(String action, Item body) => throw UnimplementedError();
}

Widget _buildRouterApp({
  required AuthUser user,
  _FakeAdminRepository? adminRepo,
  FleetRepository? fleet,
}) {
  return ProviderScope(
    overrides: [
      sessionControllerProvider.overrideWith(() => _RoleSession(user)),
      profileRepositoryProvider.overrideWithValue(_StubProfileRepo()),
      if (fleet != null) fleetRepository.overrideWithValue(fleet),
      if (adminRepo != null) adminRepositoryProvider.overrideWithValue(adminRepo),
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

  testWidgets('Un PATIENT est redirigé vers /profile et bloqué sur /staff et /admin', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    const patient = AuthUser(
      id: 'u-pat',
      fullName: 'Sami Patient',
      email: 'sami@test.tn',
      role: 'PATIENT',
    );

    await tester.pumpWidget(_buildRouterApp(user: patient));
    await tester.pumpAndSettle();

    expect(find.text('Bonjour Sami'), findsOneWidget);
    expect(find.text('Gestion des ambulances'), findsNothing);
  });

  testWidgets('Un PARAMEDIC ouvre son ambulance (E3) puis ses rapports (E6), sans les SOS ni les rendez-vous', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    const staff = AuthUser(
      id: 'u-staff',
      fullName: 'Karim Secouriste',
      email: 'karim@najdalerte.tn',
      role: 'PARAMEDIC',
    );

    await tester.pumpWidget(_buildRouterApp(user: staff, fleet: _EmptyFleet()));
    await tester.pumpAndSettle();

    expect(find.text('Bonjour Karim'), findsOneWidget);
    expect(find.text('Mon ambulance'), findsWidgets);
    expect(find.text('Aucun véhicule affecté.'), findsOneWidget);
    expect(find.text('Rendez-vous'), findsNothing);
    expect(find.text('SOS'), findsNothing);

    await tester.tap(find.text('Équipe et rapports'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Rapports'), findsOneWidget);
    expect(find.text('Équipages'), findsOneWidget);
  });

  testWidgets('Les espaces des autres rôles renvoient à l’accueil du rôle connecté', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);
    const patient = AuthUser(id: 'u-pat', fullName: 'Sami Patient', email: 'sami@test.tn', role: 'PATIENT');
    await tester.pumpWidget(_buildRouterApp(user: patient));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.text('Bonjour Sami')));
    for (final path in ['/staff', '/admin', '/hospital', '/hospital/3', '/fleet/list', '/crew/map/1', '/reports/2']) {
      router.go(path);
      await tester.pumpAndSettle();
      expect(router.state.matchedLocation, '/profile', reason: path);
    }
  });

  testWidgets('Un ADMIN est redirigé vers /admin et peut créer un compte employé', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    const admin = AuthUser(
      id: 'u-adm',
      fullName: 'Admin NAJD',
      email: 'admin@najdalerte.tn',
      role: 'ADMIN',
    );
    final repo = _FakeAdminRepository();

    await tester.pumpWidget(_buildRouterApp(user: admin, adminRepo: repo));
    await tester.pumpAndSettle();

    expect(find.text('Gestion du Staff médical'), findsOneWidget);
    expect(find.text('Amine Régulateur'), findsOneWidget);

    await tester.tap(find.text('Créer un compte employé'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Yasmine Ambulancière');
    await tester.enterText(find.byType(TextFormField).at(1), 'yasmine@najdalerte.tn');
    await tester.enterText(find.byType(TextFormField).at(3), 'StaffPass2026');

    await tester.tap(find.text('Créer le compte employé'));
    await tester.pumpAndSettle();

    expect(find.text('Yasmine Ambulancière'), findsOneWidget);
    expect(find.text('Compte employé créé avec succès.'), findsOneWidget);
  });
}
