import '../../../core/network/api_guard.dart';
import '../domain/patient_profile.dart';
import '../domain/profile_repository.dart';
import 'profile_remote_data_source.dart';

class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._remote);

  final ProfileRemoteDataSource _remote;

  @override
  Future<PatientProfile> getProfile() => guardApi(_remote.getProfile);

  @override
  Future<PatientProfile> updateProfile(UpdateProfileInput input) => guardApi(() => _remote.updateProfile(input));

  @override
  Future<List<EmergencyContact>> listContacts() => guardApi(_remote.listContacts);

  @override
  Future<EmergencyContact> createContact(EmergencyContactInput input) =>
      guardApi(() => _remote.createContact(input));

  @override
  Future<EmergencyContact> updateContact(String id, EmergencyContactInput input) =>
      guardApi(() => _remote.updateContact(id, input));

  @override
  Future<void> deleteContact(String id) => guardApi(() => _remote.deleteContact(id));
}
