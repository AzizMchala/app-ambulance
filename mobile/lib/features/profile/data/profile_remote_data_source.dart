import 'package:dio/dio.dart';

import '../../../core/utils/formatters.dart';
import '../domain/patient_profile.dart';

class ProfileRemoteDataSource {
  const ProfileRemoteDataSource(this._dio);

  final Dio _dio;

  Future<PatientProfile> getProfile() async {
    final response = await _dio.get<Object?>('/api/profile');
    return PatientProfile.fromJson((response.data! as Map).cast<String, Object?>());
  }

  Future<PatientProfile> updateProfile(UpdateProfileInput input) async {
    final response = await _dio.put<Object?>(
      '/api/profile',
      data: {
        'fullName': input.fullName.trim(),
        'phone': _clean(input.phone),
        'dateOfBirth': input.dateOfBirth == null ? null : Formatters.isoDate(input.dateOfBirth!),
        'gender': input.gender?.wire,
        'address': _clean(input.address),
        'city': _clean(input.city),
        'bloodType': input.bloodType?.label,
        'allergies': _clean(input.allergies),
        'medicalNotes': _clean(input.medicalNotes),
      },
    );
    return PatientProfile.fromJson((response.data! as Map).cast<String, Object?>());
  }

  Future<List<EmergencyContact>> listContacts() async {
    final response = await _dio.get<Object?>('/api/emergency-contacts');
    final items = (response.data! as List).cast<Object?>();
    return items.map((e) => EmergencyContact.fromJson((e! as Map).cast<String, Object?>())).toList();
  }

  Future<EmergencyContact> createContact(EmergencyContactInput input) async {
    final response = await _dio.post<Object?>(
      '/api/emergency-contacts',
      data: {
        'fullName': input.fullName.trim(),
        'relationship': _clean(input.relationship),
        'phone': input.phone.trim(),
        'isPrimary': input.isPrimary,
      },
    );
    return EmergencyContact.fromJson((response.data! as Map).cast<String, Object?>());
  }

  Future<EmergencyContact> updateContact(String id, EmergencyContactInput input) async {
    final response = await _dio.put<Object?>(
      '/api/emergency-contacts/$id',
      data: {
        'fullName': input.fullName.trim(),
        'relationship': _clean(input.relationship),
        'phone': input.phone.trim(),
        'isPrimary': input.isPrimary,
      },
    );
    return EmergencyContact.fromJson((response.data! as Map).cast<String, Object?>());
  }

  Future<void> deleteContact(String id) async {
    await _dio.delete<void>('/api/emergency-contacts/$id');
  }

  static String? _clean(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
