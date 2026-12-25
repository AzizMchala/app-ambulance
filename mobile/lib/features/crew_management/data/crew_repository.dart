import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_guard.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/crew.dart';

/// Membres d'équipage et équipe de chaque ambulance (module E6).
abstract interface class CrewRepository {
  Future<List<CrewMember>> members();
  Future<List<CrewAmbulance>> ambulances();

  /// [id] est `null` pour un nouveau membre.
  Future<void> saveMember(String? id, CrewMember member);
  Future<void> removeMember(String id);

  /// Remplace toute l'équipe de l'ambulance.
  Future<void> assign(String ambulanceId, List<String> memberIds);
}

class HttpCrewRepository implements CrewRepository {
  const HttpCrewRepository(this._dio);

  final Dio _dio;

  Future<List<T>> _list<T>(String path, T Function(Map<String, Object?>) parse) => guardApi(() async {
    final r = await _dio.get<List<Object?>>(path);
    return [for (final item in r.data!) parse(item! as Map<String, Object?>)];
  });

  @override
  Future<List<CrewMember>> members() => _list('/api/crew-members', CrewMember.fromJson);

  @override
  Future<List<CrewAmbulance>> ambulances() => _list('/api/crew-members/ambulances', CrewAmbulance.fromJson);

  @override
  Future<void> saveMember(String? id, CrewMember member) => guardApi(
    () => id == null
        ? _dio.post<void>('/api/crew-members', data: member.toJson())
        : _dio.put<void>('/api/crew-members/$id', data: member.toJson()),
  );

  @override
  Future<void> removeMember(String id) => guardApi(() => _dio.delete<void>('/api/crew-members/$id'));

  @override
  Future<void> assign(String ambulanceId, List<String> memberIds) =>
      guardApi(() => _dio.post<void>('/api/ambulances/$ambulanceId/crew', data: {'memberIds': memberIds}));
}

final crewRepositoryProvider = Provider<CrewRepository>((ref) => HttpCrewRepository(ref.watch(dioProvider)));

typedef CrewOverview = ({List<CrewAmbulance> ambulances, List<CrewMember> members});

/// Ambulances et membres, chargés ensemble pour rester cohérents à l'écran.
final crewOverviewProvider = FutureProvider.autoDispose<CrewOverview>((ref) async {
  final repo = ref.watch(crewRepositoryProvider);
  final ambulances = repo.ambulances();
  final members = repo.members();
  final loaded = await Future.wait<Object>([ambulances, members]);
  return (ambulances: loaded[0] as List<CrewAmbulance>, members: loaded[1] as List<CrewMember>);
});
