import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/session_controller.dart';
import '../../domain/patient_profile.dart';
import '../providers/profile_providers.dart';

class EmergencyContactsController extends AsyncNotifier<List<EmergencyContact>> {
  @override
  Future<List<EmergencyContact>> build() async {
    final user = ref.watch(sessionControllerProvider).value;
    if (user == null) {
      throw StateError('Authenticated user required');
    }
    return ref.read(profileRepositoryProvider).listContacts();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(profileRepositoryProvider).listContacts());
  }

  Future<void> create(EmergencyContactInput input) async {
    await ref.read(profileRepositoryProvider).createContact(input);
    final fresh = await ref.read(profileRepositoryProvider).listContacts();
    state = AsyncData(fresh);
  }

  Future<void> updateContact(String id, EmergencyContactInput input) async {
    await ref.read(profileRepositoryProvider).updateContact(id, input);
    final fresh = await ref.read(profileRepositoryProvider).listContacts();
    state = AsyncData(fresh);
  }

  Future<void> setPrimary(EmergencyContact contact) async {
    await updateContact(
      contact.id,
      EmergencyContactInput(
        fullName: contact.fullName,
        relationship: contact.relationship,
        phone: contact.phone,
        isPrimary: true,
      ),
    );
  }

  Future<void> deleteContact(String id) async {
    await ref.read(profileRepositoryProvider).deleteContact(id);
    final current = state.value;
    if (current != null) {
      state = AsyncData(current.where((c) => c.id != id).toList());
    } else {
      await refresh();
    }
  }
}

final emergencyContactsControllerProvider =
    AsyncNotifierProvider<EmergencyContactsController, List<EmergencyContact>>(EmergencyContactsController.new);
