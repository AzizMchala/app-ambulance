import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:urgences_medicales/app/router/app_router.dart';
import 'package:urgences_medicales/core/theme/app_theme.dart';
import 'package:urgences_medicales/features/admin/data/admin_repository.dart';
import 'package:urgences_medicales/features/admin/domain/staff_member.dart';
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

Widget _buildRouterApp({
  required AuthUser user,
  _FakeAdminRepository? adminRepo,
}) {
  return ProviderScope(
    overrides: [
      sessionControllerProvider.overrideWith(() => _RoleSession(user)),
      profileRepositoryProvider.overrideWithValue(_StubProfileRepo()),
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

  testWidgets('Un PARAMEDIC est redirigé vers l\'espace Staff avec les placeholders E3 et E6', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    addTearDown(tester.view.reset);

    const staff = AuthUser(
      id: 'u-staff',
      fullName: 'Karim Secouriste',
      email: 'karim@najdalerte.tn',
      role: 'PARAMEDIC',
    );

    await tester.pumpWidget(_buildRouterApp(user: staff));
    await tester.pumpAndSettle();

    expect(find.text('Module E3'), findsOneWidget);
    expect(find.text('Gestion des ambulances'), findsOneWidget);
    expect(find.text('Capteur prévu : Magnétomètre'), findsOneWidget);

    await tester.tap(find.text('Équipe & Rapport (E6)'));
    await tester.pumpAndSettle();

    expect(find.text('Module E6'), findsOneWidget);
    expect(find.text("Équipe et rapport d'ambulance"), findsOneWidget);
    expect(find.text('Capteur prévu : Gyroscope'), findsOneWidget);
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
