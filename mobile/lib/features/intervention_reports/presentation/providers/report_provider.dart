import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:projet/core/network/dio_client.dart';
import '../../data/repositories/report_repository.dart';
import '../../domain/models/intervention_report.dart';

final reportRepositoryProvider = Provider<IReportRepository>((ref) {
  final dio = ref.watch(dioProvider);
  return ReportRepository(dio);
});

class ReportListState {
  final bool isLoading;
  final List<InterventionReport> reports;
  final String? errorMessage;
  final ReportStatus? statusFilter;
  final String searchQuery;

  const ReportListState({
    this.isLoading = false,
    this.reports = const [],
    this.errorMessage,
    this.statusFilter,
    this.searchQuery = '',
  });

  ReportListState copyWith({
    bool? isLoading,
    List<InterventionReport>? reports,
    String? errorMessage,
    ReportStatus? statusFilter,
    bool clearStatusFilter = false,
    String? searchQuery,
  }) {
    return ReportListState(
      isLoading: isLoading ?? this.isLoading,
      reports: reports ?? this.reports,
      errorMessage: errorMessage,
      statusFilter: clearStatusFilter ? null : (statusFilter ?? this.statusFilter),
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class ReportListNotifier extends StateNotifier<ReportListState> {
  final IReportRepository _repository;

  ReportListNotifier(this._repository) : super(const ReportListState()) {
    loadReports();
  }

  Future<void> loadReports() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final list = await _repository.getAllReports(status: state.statusFilter);
      state = state.copyWith(isLoading: false, reports: list);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  void filterByStatus(ReportStatus? status) {
    if (status == null) {
      state = state.copyWith(clearStatusFilter: true);
    } else {
      state = state.copyWith(statusFilter: status);
    }
    loadReports();
  }

  void updateSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<void> syncOfflineDraftsWithBackend() async {
    final currentList = List<InterventionReport>.from(state.reports);
    for (final report in currentList) {
      try {
        await _repository.createReport(report);
        if (report.isSubmitted) {
          await _repository.submitReport(report.id);
        }
      } catch (_) {}
    }
    await loadReports();
  }

  Future<InterventionReport?> saveDraft(InterventionReport report) async {
    try {
      InterventionReport result;
      if (report.id.isEmpty) {
        result = await _repository.createReport(report.copyWith(status: ReportStatus.draft));
      } else {
        result = await _repository.updateReport(report.copyWith(status: ReportStatus.draft));
      }
      await loadReports();
      return result;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }

  Future<bool> deleteReport(String id) async {
    try {
      await _repository.deleteReport(id);
      await loadReports();
      return true;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  Future<InterventionReport?> submitReport(InterventionReport report) async {
    try {
      InterventionReport saved;
      if (report.id.isEmpty) {
        saved = await _repository.createReport(report.copyWith(status: ReportStatus.draft));
      } else {
        saved = await _repository.updateReport(report.copyWith(status: ReportStatus.draft));
      }
      final submitted = await _repository.submitReport(saved.id);
      await loadReports();
      return submitted;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }
}

final reportListNotifierProvider = StateNotifierProvider<ReportListNotifier, ReportListState>((ref) {
  final repo = ref.watch(reportRepositoryProvider);
  return ReportListNotifier(repo);
});

final reportDetailProvider = FutureProvider.family<InterventionReport, String>((ref, id) async {
  final repo = ref.watch(reportRepositoryProvider);
  return repo.getReportById(id);
});
