import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/dio_provider.dart';
import '../auth/presentation/session_controller.dart';

typedef Item = Map<String, dynamic>;

abstract interface class FleetRepository {
  Future<Item> read();
  Future<int> send(String action, Item body);
}

class HttpFleet implements FleetRepository {
  HttpFleet(this.dio);
  final Dio dio;
  @override
  Future<Item> read() async => (await dio.get<Item>('/api/fleet')).data!;
  @override
  Future<int> send(String action, Item body) async =>
      (await dio.post<Item>('/api/fleet/$action', data: body)).data!['id']
          as int;
}

final fleetRepository = Provider<FleetRepository>(
  (ref) => HttpFleet(ref.watch(dioProvider)),
);
final fleetData = FutureProvider.autoDispose<Item>((ref) {
  ref.watch(sessionControllerProvider);
  return ref.watch(fleetRepository).read();
});

String problem(Object e) {
  if (e is StateError) return e.message;
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Item && data['message'] is String) {
      return data['message'] as String;
    }
    if (e.response?.statusCode == 403) {
      return 'Accès refusé. Vérifiez votre profil avec l’hôpital.';
    }
  }
  return 'Serveur indisponible. Vérifiez la connexion et réessayez.';
}

extension Rows on Item {
  List<Item> rows(String key) => (this[key] as List<dynamic>).cast<Item>();
}

const states = {
  'AVAILABLE': 'Disponible',
  'ASSIGNED': 'Affectée',
  'MAINTENANCE': 'En maintenance',
  'OUT_OF_SERVICE': 'Hors service',
  'EN_ROUTE': 'En route',
  'ON_SITE': 'Sur place',
  'TRANSPORTING': 'Transport en cours',
  'ARRIVED': 'Arrivée',
  'COMPLETED': 'Terminée',
  'CANCELLED': 'Annulée',
  'BASIC': 'Standard',
  'MEDICALIZED': 'Médicalisée',
  'INTENSIVE_CARE': 'Soins intensifs',
};

String localTime(dynamic value) => value == null
    ? 'Non renseigné'
    : DateTime.parse(value as String).toLocal().toString().substring(0, 16);
