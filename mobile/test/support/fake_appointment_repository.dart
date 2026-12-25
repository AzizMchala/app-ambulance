import 'package:urgences_medicales/core/errors/app_failure.dart';
import 'package:urgences_medicales/shared/models/page_result.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_draft.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_filter_query.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_modification_request.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_status.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/appointment_time_slot.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/hospital.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/hospital_statistics.dart';
import 'package:urgences_medicales/features/appointments/domain/entities/verify_qr_result.dart';
import 'package:urgences_medicales/features/appointments/domain/repositories/appointment_repository.dart';
import 'package:urgences_medicales/features/appointments/data/datasources/appointment_remote_data_source.dart';

/// Dépôt en mémoire, pour les tests uniquement.
class FakeAppointmentRepository implements AppointmentRepository {
  FakeAppointmentRepository(this._remoteDataSource, {bool useMockFallback = true})
      : _useMockFallback = useMockFallback;

  final AppointmentRemoteDataSource _remoteDataSource;
  final bool _useMockFallback;

  final List<Appointment> _mockStore = _initialMockAppointments();
  final List<AppointmentModificationRequest> _mockModifications = _initialMockModifications();

  static List<Hospital> _mockHospitals() => const [
        Hospital(
          id: 1,
          name: 'Hôpital Habib Bourguiba',
          address: 'Avenue Habib Bourguiba',
          city: 'Tunis',
          phone: '+216 71 123 456',
          department: 'Cardiologie',
          availableDays: [1, 2, 3, 4, 5],
        ),
        Hospital(
          id: 2,
          name: 'Hôpital Charles Nicolle',
          address: 'Boulevard 9 Avril 1938',
          city: 'Tunis',
          phone: '+216 71 987 654',
          department: 'Médecine Générale',
          availableDays: [1, 2, 3, 4, 5, 6],
        ),
        Hospital(
          id: 3,
          name: 'Hôpital Mami Aryana',
          address: 'Route de la Soukra',
          city: 'Ariana',
          phone: '+216 71 555 333',
          department: 'Pneumologie',
          availableDays: [1, 2, 3, 4, 5],
        ),
        Hospital(
          id: 4,
          name: 'Hôpital d\'Enfants Béchir Hamza',
          address: 'Place Bab Saadoun',
          city: 'Tunis',
          phone: '+216 71 222 111',
          department: 'Pédiatrie',
          availableDays: [1, 2, 3, 4, 5],
        ),
      ];

  static List<Appointment> _initialMockAppointments() {
    final now = DateTime.now();
    return [
      Appointment(
        id: 101,
        hospitalId: 1,
        hospitalName: 'Hôpital Habib Bourguiba',
        department: 'Cardiologie',
        appointmentDate: now.add(const Duration(days: 2)),
        timeSlot: '09:00 - 09:30',
        reason: 'Consultation de suivi cardiaque',
        additionalInfo: 'Apporter les derniers bilans sanguins.',
        status: AppointmentStatus.confirmed,
        decisionMessage: 'Rendez-vous confirmé. Veuillez vous présenter 15 minutes à l\'avance au guichet 3.',
        qrToken: 'PASS-CONFIRMED101',
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(days: 1)),
      ),
      Appointment(
        id: 102,
        hospitalId: 2,
        hospitalName: 'Hôpital Charles Nicolle',
        department: 'Médecine Générale',
        appointmentDate: now.add(const Duration(days: 5)),
        timeSlot: '11:00 - 11:30',
        reason: 'Visite de contrôle annuelle',
        additionalInfo: null,
        status: AppointmentStatus.pending,
        decisionMessage: null,
        createdAt: now.subtract(const Duration(hours: 3)),
        updatedAt: now.subtract(const Duration(hours: 3)),
      ),
    ];
  }

  static List<AppointmentModificationRequest> _initialMockModifications() {
    return [];
  }

  List<Appointment> _applyFilter(List<Appointment> source, AppointmentFilterQuery? filter) {
    if (filter == null || filter.isEmpty) return List.from(source);

    final filtered = source.where((a) {
      if (filter.search != null && filter.search!.trim().isNotEmpty) {
        final term = filter.search!.trim().toLowerCase();
        final matchHospital = a.hospitalName.toLowerCase().contains(term);
        final matchDept = a.department.toLowerCase().contains(term);
        final matchReason = a.reason.toLowerCase().contains(term);
        if (!matchHospital && !matchDept && !matchReason) return false;
      }

      if (filter.hospitalId != null && a.hospitalId != filter.hospitalId) {
        return false;
      }

      if (filter.department != null && filter.department!.trim().isNotEmpty) {
        if (!a.department.toLowerCase().contains(filter.department!.trim().toLowerCase())) {
          return false;
        }
      }

      if (filter.status != null && a.status != filter.status) {
        return false;
      }

      if (filter.timeSlot != null && filter.timeSlot!.trim().isNotEmpty) {
        if (a.timeSlot != filter.timeSlot!.trim()) return false;
      }

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final apptDate = DateTime(a.appointmentDate.year, a.appointmentDate.month, a.appointmentDate.day);

      if (filter.date != null) {
        final exact = DateTime(filter.date!.year, filter.date!.month, filter.date!.day);
        if (apptDate != exact) return false;
      } else if (filter.startDate != null || filter.endDate != null) {
        if (filter.startDate != null) {
          final start = DateTime(filter.startDate!.year, filter.startDate!.month, filter.startDate!.day);
          if (apptDate.isBefore(start)) return false;
        }
        if (filter.endDate != null) {
          final end = DateTime(filter.endDate!.year, filter.endDate!.month, filter.endDate!.day);
          if (apptDate.isAfter(end)) return false;
        }
      } else {
        switch (filter.quickDateFilter) {
          case QuickDateFilter.today:
            if (apptDate != today) return false;
            break;
          case QuickDateFilter.tomorrow:
            if (apptDate != today.add(const Duration(days: 1))) return false;
            break;
          case QuickDateFilter.thisWeek:
            final start = today.subtract(Duration(days: today.weekday - 1));
            final end = today.add(Duration(days: 7 - today.weekday));
            if (apptDate.isBefore(start) || apptDate.isAfter(end)) return false;
            break;
          case QuickDateFilter.thisMonth:
            final start = DateTime(today.year, today.month, 1);
            final end = DateTime(today.year, today.month + 1, 0);
            if (apptDate.isBefore(start) || apptDate.isAfter(end)) return false;
            break;
          case QuickDateFilter.none:
            break;
        }
      }

      return true;
    }).toList();

    filtered.sort((a, b) {
      int cmp;
      if (filter.sortBy == 'appointmentDate') {
        cmp = a.appointmentDate.compareTo(b.appointmentDate);
      } else if (filter.sortBy == 'hospitalName') {
        cmp = a.hospitalName.compareTo(b.hospitalName);
      } else {
        cmp = a.createdAt.compareTo(b.createdAt);
      }
      return filter.sortOrder.toUpperCase() == 'ASC' ? cmp : -cmp;
    });

    return filtered;
  }

  @override
  Future<PageResult<Appointment>> list({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) async {
    try {
      return await _remoteDataSource.list(filter: filter, page: page, size: size);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final filtered = _applyFilter(_mockStore, filter);
        final start = page * size;
        final slice = filtered.skip(start).take(size).toList();
        return PageResult(
          items: slice,
          page: page,
          size: size,
          totalElements: filtered.length,
          totalPages: (filtered.length / size).ceil(),
        );
      }
      rethrow;
    }
  }

  @override
  Future<PageResult<Appointment>> searchHospitalAppointments({
    AppointmentFilterQuery? filter,
    int page = 0,
    int size = 20,
  }) async {
    try {
      return await _remoteDataSource.searchHospitalAppointments(filter: filter, page: page, size: size);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final filtered = _applyFilter(_mockStore, filter);
        final start = page * size;
        final slice = filtered.skip(start).take(size).toList();
        return PageResult(
          items: slice,
          page: page,
          size: size,
          totalElements: filtered.length,
          totalPages: (filtered.length / size).ceil(),
        );
      }
      rethrow;
    }
  }

  @override
  Future<Appointment> getById(int id) async {
    try {
      return await _remoteDataSource.getById(id);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        return _mockStore.firstWhere(
          (a) => a.id == id,
          orElse: () => throw const NotFoundFailure(),
        );
      }
      rethrow;
    }
  }

  @override
  Future<Appointment> create(AppointmentDraft draft) async {
    try {
      return await _remoteDataSource.create(draft);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final exists = _mockStore.any((a) =>
            a.hospitalId == draft.hospitalId &&
            a.appointmentDate.year == draft.appointmentDate.year &&
            a.appointmentDate.month == draft.appointmentDate.month &&
            a.appointmentDate.day == draft.appointmentDate.day &&
            a.timeSlot == draft.timeSlot &&
            !a.status.isTerminal);

        if (exists) {
          throw const ApiFailure(
            status: 409,
            code: 'APPOINTMENT_SLOT_TAKEN',
            message: 'Ce créneau horaire est déjà réservé pour cette date.',
          );
        }

        final now = DateTime.now();
        final created = Appointment(
          id: _mockStore.length + 105,
          hospitalId: draft.hospitalId,
          hospitalName: draft.hospitalName,
          department: draft.department,
          appointmentDate: draft.appointmentDate,
          timeSlot: draft.timeSlot,
          reason: draft.reason,
          additionalInfo: draft.additionalInfo,
          status: AppointmentStatus.pending,
          createdAt: now,
          updatedAt: now,
        );
        _mockStore.insert(0, created);
        return created;
      }
      rethrow;
    }
  }

  @override
  Future<Appointment> update(int id, AppointmentDraft draft) async {
    try {
      return await _remoteDataSource.update(id, draft);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final index = _mockStore.indexWhere((a) => a.id == id);
        if (index == -1) throw const NotFoundFailure();

        final now = DateTime.now();
        final updated = _mockStore[index].copyWith(
          hospitalId: draft.hospitalId,
          hospitalName: draft.hospitalName,
          department: draft.department,
          appointmentDate: draft.appointmentDate,
          timeSlot: draft.timeSlot,
          reason: draft.reason,
          additionalInfo: draft.additionalInfo,
          updatedAt: now,
        );
        _mockStore[index] = updated;
        return updated;
      }
      rethrow;
    }
  }

  @override
  Future<Appointment> cancel(int id) async {
    try {
      return await _remoteDataSource.cancel(id);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final index = _mockStore.indexWhere((a) => a.id == id);
        if (index == -1) throw const NotFoundFailure();

        final now = DateTime.now();
        final cancelled = _mockStore[index].copyWith(
          status: AppointmentStatus.cancelled,
          updatedAt: now,
        );
        _mockStore[index] = cancelled;
        return cancelled;
      }
      rethrow;
    }
  }

  @override
  Future<Appointment> decideAppointment({
    required int appointmentId,
    required AppointmentStatus status,
    String? message,
  }) async {
    try {
      return await _remoteDataSource.decideAppointment(
        appointmentId: appointmentId,
        status: status,
        message: message,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final index = _mockStore.indexWhere((a) => a.id == appointmentId);
        if (index == -1) throw const NotFoundFailure();

        final now = DateTime.now();
        final updated = _mockStore[index].copyWith(
          status: status,
          decisionMessage: message,
          qrToken: status == AppointmentStatus.confirmed ? 'PASS-${_mockStore[index].id}' : null,
          updatedAt: now,
        );
        _mockStore[index] = updated;
        return updated;
      }
      rethrow;
    }
  }

  @override
  Future<List<Hospital>> getHospitals() async {
    try {
      return await _remoteDataSource.getHospitals();
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        return _mockHospitals();
      }
      rethrow;
    }
  }

  @override
  Future<List<AppointmentTimeSlot>> getAvailableSlots({
    required int hospitalId,
    String? department,
    required DateTime date,
  }) async {
    try {
      return await _remoteDataSource.getAvailableSlots(
        hospitalId: hospitalId,
        department: department,
        date: date,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final allSlots = [
          '08:30 - 09:00',
          '09:00 - 09:30',
          '09:30 - 10:00',
          '10:00 - 10:30',
          '10:30 - 11:00',
          '11:00 - 11:30',
          '14:00 - 14:30',
          '14:30 - 15:00',
          '15:00 - 15:30',
        ];

        final bookedSlots = _mockStore
            .where((a) =>
                a.hospitalId == hospitalId &&
                (department == null || department.isEmpty || a.department.toLowerCase() == department.toLowerCase()) &&
                a.appointmentDate.year == date.year &&
                a.appointmentDate.month == date.month &&
                a.appointmentDate.day == date.day &&
                !a.status.isTerminal)
            .map((a) => a.timeSlot)
            .toSet();

        return allSlots
            .map((slot) => AppointmentTimeSlot(
                  slot: slot,
                  isAvailable: !bookedSlots.contains(slot),
                ))
            .toList();
      }
      rethrow;
    }
  }

  @override
  Future<VerifyQrResult> verifyQrCode({
    required String token,
    int? staffHospitalId,
  }) async {
    try {
      return await _remoteDataSource.verifyQrCode(
        token: token,
        staffHospitalId: staffHospitalId,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final cleanedToken = token.trim();
        final appt = _mockStore.firstWhere(
          (a) => a.qrToken == cleanedToken || 'PASS-${a.id}' == cleanedToken,
          orElse: () => throw const ApiFailure(
            status: 404,
            code: 'INVALID_QR_TOKEN',
            message: 'Ce QR Code n\'est pas valide ou n\'existe pas.',
          ),
        );

        if (appt.status == AppointmentStatus.rejected) {
          throw const ApiFailure(status: 400, code: 'APPOINTMENT_REJECTED', message: 'Ce rendez-vous a été refusé.');
        }
        if (appt.status == AppointmentStatus.cancelled) {
          throw const ApiFailure(status: 400, code: 'APPOINTMENT_CANCELLED', message: 'Ce rendez-vous a été annulé.');
        }
        if (appt.status == AppointmentStatus.pending) {
          throw const ApiFailure(status: 400, code: 'APPOINTMENT_PENDING', message: 'Ce rendez-vous n\'a pas encore été confirmé par l\'hôpital.');
        }

        if (staffHospitalId != null && staffHospitalId != appt.hospitalId) {
          throw const ApiFailure(status: 403, code: 'WRONG_HOSPITAL', message: 'Ce rendez-vous n\'appartient pas à votre établissement.');
        }

        return VerifyQrResult(
          id: appt.id,
          patientName: 'Aziz Patient',
          hospitalId: appt.hospitalId,
          hospitalName: appt.hospitalName,
          department: appt.department,
          appointmentDate: appt.appointmentDate,
          timeSlot: appt.timeSlot,
          reason: appt.reason,
          status: appt.status,
          checkedIn: appt.checkedIn,
          checkedInAt: appt.checkedInAt,
        );
      }
      rethrow;
    }
  }

  @override
  Future<VerifyQrResult> checkInAppointment({
    required int appointmentId,
    int? staffHospitalId,
  }) async {
    try {
      return await _remoteDataSource.checkInAppointment(
        appointmentId: appointmentId,
        staffHospitalId: staffHospitalId,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final index = _mockStore.indexWhere((a) => a.id == appointmentId);
        if (index == -1) throw const NotFoundFailure();

        final appt = _mockStore[index];
        if (staffHospitalId != null && staffHospitalId != appt.hospitalId) {
          throw const ApiFailure(status: 403, code: 'WRONG_HOSPITAL', message: 'Ce rendez-vous n\'appartient pas à votre établissement.');
        }

        if (appt.checkedIn) {
          throw const ApiFailure(status: 409, code: 'ALREADY_CHECKED_IN', message: 'Ce rendez-vous a déjà fait l\'objet d\'un enregistrement d\'arrivée.');
        }

        final now = DateTime.now();
        final checkedInAppt = appt.copyWith(checkedIn: true, checkedInAt: now);
        _mockStore[index] = checkedInAppt;

        return VerifyQrResult(
          id: checkedInAppt.id,
          patientName: 'Aziz Patient',
          hospitalId: checkedInAppt.hospitalId,
          hospitalName: checkedInAppt.hospitalName,
          department: checkedInAppt.department,
          appointmentDate: checkedInAppt.appointmentDate,
          timeSlot: checkedInAppt.timeSlot,
          reason: checkedInAppt.reason,
          status: checkedInAppt.status,
          checkedIn: true,
          checkedInAt: now,
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> updateHospitalSchedule({
    required int hospitalId,
    required String workingHoursStart,
    required String workingHoursEnd,
    required int slotDurationMinutes,
    required String availableDays,
  }) async {
    try {
      await _remoteDataSource.updateHospitalSchedule(
        hospitalId: hospitalId,
        workingHoursStart: workingHoursStart,
        workingHoursEnd: workingHoursEnd,
        slotDurationMinutes: slotDurationMinutes,
        availableDays: availableDays,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> blockSlot({
    required int hospitalId,
    String? department,
    required DateTime blockedDate,
    String? timeSlot,
    String? reason,
  }) async {
    try {
      await _remoteDataSource.blockSlot(
        hospitalId: hospitalId,
        department: department,
        blockedDate: blockedDate,
        timeSlot: timeSlot,
        reason: reason,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        return;
      }
      rethrow;
    }
  }

  @override
  Future<void> unblockSlot(int id) async {
    try {
      await _remoteDataSource.unblockSlot(id);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        return;
      }
      rethrow;
    }
  }

  @override
  Future<HospitalStatistics> getHospitalStatistics({
    int? hospitalId,
    int? year,
  }) async {
    try {
      return await _remoteDataSource.getHospitalStatistics(hospitalId: hospitalId, year: year);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final selectedYear = year ?? DateTime.now().year;
        final list = _mockStore.where((a) {
          return (hospitalId == null || a.hospitalId == hospitalId) &&
              a.createdAt.year == selectedYear;
        }).toList();

        final total = list.length;
        final confirmed = list.where((a) => a.status == AppointmentStatus.confirmed).length;
        final pending = list.where((a) => a.status == AppointmentStatus.pending).length;
        final cancelled = list.where((a) => a.status == AppointmentStatus.cancelled).length;
        final rejected = list.where((a) => a.status == AppointmentStatus.rejected).length;
        final completed = list.where((a) => a.status == AppointmentStatus.completed).length;

        final monthCounts = <int, int>{};
        for (var m = 1; m <= 12; m++) {
          monthCounts[m] = 0;
        }

        for (final a in list) {
          final m = a.createdAt.month;
          monthCounts[m] = (monthCounts[m] ?? 0) + 1;
        }

        final breakdown = <MonthlyAppointmentCount>[];
        var peakMonth = 1;
        var maxCount = -1;

        for (var m = 1; m <= 12; m++) {
          final c = monthCounts[m] ?? 0;
          breakdown.add(MonthlyAppointmentCount(month: m, count: c));
          if (c > maxCount) {
            maxCount = c;
            peakMonth = m;
          }
        }

        final average = total / 12.0;

        return HospitalStatistics(
          totalAppointments: total,
          confirmedAppointments: confirmed,
          pendingAppointments: pending,
          cancelledAppointments: cancelled,
          rejectedAppointments: rejected,
          completedAppointments: completed,
          selectedYear: selectedYear,
          peakMonth: peakMonth,
          monthlyAverage: double.parse(average.toStringAsFixed(2)),
          monthlyBreakdown: breakdown,
        );
      }
      rethrow;
    }
  }

  // =========================================================================
  // DEMANDES DE MODIFICATION (WORKFLOW DE VALIDATION HÔPITAL)
  // =========================================================================

  @override
  Future<AppointmentModificationRequest> createModificationRequest({
    required int appointmentId,
    required AppointmentDraft draft,
    String? patientMessage,
  }) async {
    try {
      return await _remoteDataSource.createModificationRequest(
        appointmentId: appointmentId,
        newDate: draft.appointmentDate,
        newTimeSlot: draft.timeSlot,
        newReason: draft.reason,
        patientMessage: patientMessage,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final appt = _mockStore.firstWhere(
          (a) => a.id == appointmentId,
          orElse: () => throw const NotFoundFailure(),
        );

        if (!appt.isCancellable) {
          throw const ApiFailure(
            status: 409,
            code: 'INVALID_STATUS_TRANSITION',
            message: 'Ce rendez-vous ne peut pas faire l\'objet d\'une demande de modification.',
          );
        }

        final hasPending = _mockModifications.any((m) =>
            m.appointmentId == appointmentId && m.status.isPending);

        if (hasPending) {
          throw const ApiFailure(
            status: 409,
            code: 'MODIFICATION_ALREADY_PENDING',
            message: 'Une demande de modification est déjà en attente d\'approbation pour ce rendez-vous.',
          );
        }

        final now = DateTime.now();
        final mod = AppointmentModificationRequest(
          id: _mockModifications.length + 501,
          appointmentId: appt.id,
          patientId: 1,
          hospitalId: appt.hospitalId,
          hospitalName: appt.hospitalName,
          oldDate: appt.appointmentDate,
          oldTimeSlot: appt.timeSlot,
          oldReason: appt.reason,
          newDate: draft.appointmentDate,
          newTimeSlot: draft.timeSlot,
          newReason: draft.reason,
          patientMessage: patientMessage,
          status: ModificationStatus.pending,
          createdAt: now,
        );

        _mockModifications.insert(0, mod);
        return mod;
      }
      rethrow;
    }
  }

  @override
  Future<PageResult<AppointmentModificationRequest>> getPatientModifications({
    int page = 0,
    int size = 20,
  }) async {
    try {
      return await _remoteDataSource.getPatientModifications(page: page, size: size);
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final start = page * size;
        final slice = _mockModifications.skip(start).take(size).toList();
        return PageResult(
          items: slice,
          page: page,
          size: size,
          totalElements: _mockModifications.length,
          totalPages: (_mockModifications.length / size).ceil(),
        );
      }
      rethrow;
    }
  }

  @override
  Future<PageResult<AppointmentModificationRequest>> getHospitalPendingModifications({
    int? hospitalId,
    int page = 0,
    int size = 20,
  }) async {
    try {
      return await _remoteDataSource.getHospitalPendingModifications(
        hospitalId: hospitalId,
        page: page,
        size: size,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final filtered = _mockModifications
            .where((m) =>
                m.status.isPending &&
                (hospitalId == null || m.hospitalId == hospitalId))
            .toList();

        final start = page * size;
        final slice = filtered.skip(start).take(size).toList();
        return PageResult(
          items: slice,
          page: page,
          size: size,
          totalElements: filtered.length,
          totalPages: (filtered.length / size).ceil(),
        );
      }
      rethrow;
    }
  }

  @override
  Future<AppointmentModificationRequest> reviewModificationRequest({
    required int requestId,
    required bool approved,
    String? hospitalResponse,
  }) async {
    try {
      return await _remoteDataSource.reviewModificationRequest(
        requestId: requestId,
        approved: approved,
        hospitalResponse: hospitalResponse,
      );
    } catch (e) {
      if (_useMockFallback && (e is NotFoundFailure || e is NetworkFailure || e is ServerFailure)) {
        final index = _mockModifications.indexWhere((m) => m.id == requestId);
        if (index == -1) throw const NotFoundFailure();

        final mod = _mockModifications[index];
        if (!mod.status.isPending) {
          throw const ApiFailure(
            status: 409,
            code: 'INVALID_STATUS_TRANSITION',
            message: 'Cette demande de modification a déjà été traitée.',
          );
        }

        final now = DateTime.now();

        if (approved) {
          final apptIndex = _mockStore.indexWhere((a) => a.id == mod.appointmentId);
          if (apptIndex != -1) {
            _mockStore[apptIndex] = _mockStore[apptIndex].copyWith(
              appointmentDate: mod.newDate,
              timeSlot: mod.newTimeSlot,
              reason: mod.newReason,
              updatedAt: now,
            );
          }

          final updatedMod = mod.copyWith(
            status: ModificationStatus.approved,
            hospitalResponse: hospitalResponse,
            reviewedAt: now,
          );
          _mockModifications[index] = updatedMod;
          return updatedMod;
        } else {
          final updatedMod = mod.copyWith(
            status: ModificationStatus.rejected,
            hospitalResponse: hospitalResponse,
            reviewedAt: now,
          );
          _mockModifications[index] = updatedMod;
          return updatedMod;
        }
      }
      rethrow;
    }
  }
}
