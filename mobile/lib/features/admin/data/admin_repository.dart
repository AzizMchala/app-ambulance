import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_guard.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/staff_member.dart';

/// Dépôt d'administration pour créer et gérer les comptes Staff (RESPONDER / PARAMEDIC).
class AdminRepository {
  const AdminRepository(this._dio);

  final Dio _dio;

  Future<List<StaffMember>> listStaff() => guardApi(() async {
        final r = await _dio.get<Object?>('/api/admin/staff');
        final raw = r.data as List;
        return raw
            .whereType<Map<Object?, Object?>>()
            .map((m) => StaffMember.fromJson(m.cast<String, Object?>()))
            .toList();
      });

  Future<StaffMember> createStaff({
    required String fullName,
    required String email,
    String? phone,
    required String password,
    required String role,
  }) =>
      guardApi(() async {
        final cleanPhone = phone?.trim();
        final r = await _dio.post<Object?>(
          '/api/admin/staff',
          data: {
            'fullName': fullName.trim(),
            'email': email.trim(),
            if (cleanPhone != null && cleanPhone.isNotEmpty) 'phone': cleanPhone,
            'password': password,
            'role': role,
          },
        );
        return StaffMember.fromJson((r.data! as Map).cast<String, Object?>());
      });

  Future<StaffMember> setStaffActive(String id, bool isActive) => guardApi(() async {
        final r = await _dio.patch<Object?>(
          '/api/admin/staff/$id/status',
          data: {'isActive': isActive},
        );
        return StaffMember.fromJson((r.data! as Map).cast<String, Object?>());
      });
}

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => AdminRepository(ref.watch(dioProvider)),
);

class StaffDirectoryController extends AsyncNotifier<List<StaffMember>> {
  @override
  Future<List<StaffMember>> build() => ref.read(adminRepositoryProvider).listStaff();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(adminRepositoryProvider).listStaff());
  }

  Future<void> createStaff({
    required String fullName,
    required String email,
    String? phone,
    required String password,
    required String role,
  }) async {
    final created = await ref.read(adminRepositoryProvider).createStaff(
          fullName: fullName,
          email: email,
          phone: phone,
          password: password,
          role: role,
        );
    final current = state.value ?? const <StaffMember>[];
    state = AsyncData([created, ...current]);
  }

  Future<void> toggleStatus(StaffMember member) async {
    final updated = await ref.read(adminRepositoryProvider).setStaffActive(member.id, !member.isActive);
    final current = state.value ?? const <StaffMember>[];
    state = AsyncData([
      for (final m in current)
        if (m.id == updated.id) updated else m,
    ]);
  }
}

final staffDirectoryProvider = AsyncNotifierProvider<StaffDirectoryController, List<StaffMember>>(
  StaffDirectoryController.new,
);
