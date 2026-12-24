import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/session_controller.dart';
import '../../domain/patient_profile.dart';
import '../providers/profile_providers.dart';

class ProfileController extends AsyncNotifier<PatientProfile> {
  @override
  Future<PatientProfile> build() async {
    final user = ref.watch(sessionControllerProvider).value;
    if (user == null) {
      throw StateError('Authenticated user required');
    }
    return ref.read(profileRepositoryProvider).getProfile();
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(profileRepositoryProvider).getProfile());
  }

  Future<PatientProfile> save(UpdateProfileInput input) async {
    final updated = await ref.read(profileRepositoryProvider).updateProfile(input);
    state = AsyncData(updated);
    return updated;
  }
}

final profileControllerProvider = AsyncNotifierProvider<ProfileController, PatientProfile>(ProfileController.new);
