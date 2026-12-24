import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urgences_medicales/features/appointments/data/repositories/appointment_repository_impl.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_draft.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_status.dart';
import 'package:urgences_medicales/features/appointments/presentation/controllers/appointment_detail_controller.dart';
import 'package:urgences_medicales/features/appointments/presentation/controllers/appointment_form_controller.dart';
import 'package:urgences_medicales/features/appointments/presentation/controllers/appointment_list_controller.dart';
import 'package:urgences_medicales/features/appointments/presentation/providers/appointment_providers.dart';

import 'appointment_domain_test.dart';

void main() {
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        appointmentRepositoryProvider.overrideWithValue(
          AppointmentRepositoryImpl(
            FakeAppointmentRemoteDataSource(),
            useMockFallback: true,
          ),
        ),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  group('AppointmentListController', () {
    test('charge la liste des rendez-vous au démarrage', () async {
      final listState = await container.read(appointmentListControllerProvider.future);
      expect(listState.items, isNotEmpty);
      expect(listState.items.length, greaterThanOrEqualTo(2));
    });

    test('rafraîchit la liste avec succès', () async {
      final notifier = container.read(appointmentListControllerProvider.notifier);
      await notifier.refresh();

      final listState = await container.read(appointmentListControllerProvider.future);
      expect(listState.items, isNotEmpty);
    });
  });

  group('AppointmentFormController & DetailController', () {
    test('crée un rendez-vous et met à jour la liste', () async {
      final formNotifier = container.read(appointmentFormControllerProvider.notifier);

      final draft = AppointmentDraft(
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: DateTime.now().add(const Duration(days: 3)),
        timeSlot: '15:00 - 15:30',
        reason: 'Consultation de suivi après test',
      );

      final created = await formNotifier.createAppointment(draft);
      expect(created, isNotNull);
      expect(created!.status, AppointmentStatus.pending);

      final listState = await container.read(appointmentListControllerProvider.future);
      expect(listState.items.any((a) => a.id == created.id), isTrue);
    });

    test('annule un rendez-vous via DetailController', () async {
      final detailNotifier = container.read(appointmentDetailControllerProvider(102).notifier);
      final success = await detailNotifier.cancelAppointment();
      expect(success, isTrue);

      final detailState = await container.read(appointmentDetailControllerProvider(102).future);
      expect(detailState.status, AppointmentStatus.cancelled);
    });
  });
}
