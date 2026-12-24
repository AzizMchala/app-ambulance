import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_filter_query.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_status.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';

import 'appointment_domain_test.dart';

void main() {
  late AppointmentRepository repo;

  setUp(() {
    repo = AppointmentRepositoryImpl(FakeAppointmentRemoteDataSource(), useMockFallback: true);
  });

  group('Appointment Search & Advanced Filtering', () {
    test('recherche par nom d\'hôpital', () async {
      final filter = const AppointmentFilterQuery(search: 'Habib');
      final result = await repo.list(filter: filter);

      expect(result.items, isNotEmpty);
      expect(result.items.every((a) => a.hospitalName.contains('Habib')), isTrue);
    });

    test('recherche par service médical', () async {
      final filter = const AppointmentFilterQuery(department: 'Cardiologie');
      final result = await repo.list(filter: filter);

      expect(result.items, isNotEmpty);
      expect(result.items.every((a) => a.department == 'Cardiologie'), isTrue);
    });

    test('filtrage par statut', () async {
      final filter = const AppointmentFilterQuery(status: AppointmentStatus.confirmed);
      final result = await repo.list(filter: filter);

      expect(result.items, isNotEmpty);
      expect(result.items.every((a) => a.status == AppointmentStatus.confirmed), isTrue);
    });

    test('combinaison de plusieurs filtres', () async {
      final filter = const AppointmentFilterQuery(
        search: 'Bourguiba',
        status: AppointmentStatus.confirmed,
      );
      final result = await repo.list(filter: filter);

      expect(result.items.length, 1);
      expect(result.items.first.hospitalName, contains('Habib Bourguiba'));
      expect(result.items.first.status, AppointmentStatus.confirmed);
    });

    test('réinitialisation des filtres restaure la liste complète', () async {
      final emptyFilter = const AppointmentFilterQuery();
      final fullResult = await repo.list(filter: emptyFilter);

      expect(fullResult.items.length, greaterThanOrEqualTo(2));
    });

    test('résultat vide si aucun rendez-vous ne correspond', () async {
      final filter = const AppointmentFilterQuery(search: 'HôpitalInexistant123');
      final result = await repo.list(filter: filter);

      expect(result.items, isEmpty);
      expect(result.totalElements, 0);
    });
  });
}
