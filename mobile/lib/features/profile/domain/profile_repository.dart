import 'patient_profile.dart';

/// Contrat d'accès aux données du module E1 (profil médical et contacts d'urgence).
abstract interface class ProfileRepository {
  Future<PatientProfile> getProfile();

  Future<PatientProfile> updateProfile(UpdateProfileInput input);

  Future<List<EmergencyContact>> listContacts();

  Future<EmergencyContact> createContact(EmergencyContactInput input);

  Future<EmergencyContact> updateContact(String id, EmergencyContactInput input);

  Future<void> deleteContact(String id);
}
