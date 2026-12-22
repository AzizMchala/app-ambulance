import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:projet/features/intervention_reports/data/repositories/report_repository.dart';
import 'package:projet/features/intervention_reports/domain/models/intervention_report.dart';

void main() {
  group('Intervention Reports Tests', () {
    late ReportRepository repository;

    setUp(() {
      repository = ReportRepository(Dio());
    });

    test('getAllReports returns mock reports', () async {
      final reports = await repository.getAllReports();
      expect(reports, isNotEmpty);
      expect(reports.first.interventionId, equals('INT-2026-001'));
    });

    test('createReport creates a new draft report', () async {
      final newReport = InterventionReport(
        id: 'rep-test-01',
        interventionId: 'INT-TEST-001',
        ambulanceId: 'amb-101',
        status: ReportStatus.draft,
        interventionDate: DateTime.now(),
        briefDescription: 'Test de création de rapport',
      );

      final created = await repository.createReport(newReport);
      expect(created.interventionId, equals('INT-TEST-001'));
      expect(created.status, equals(ReportStatus.draft));
    });

    test('submitReport changes status to submitted', () async {
      final submitted = await repository.submitReport('rep-002');
      expect(submitted.status, equals(ReportStatus.submitted));
      expect(submitted.isSubmitted, isTrue);
    });

    test('ReportStatus enum parses strings correctly', () {
      expect(ReportStatus.fromString('DRAFT'), equals(ReportStatus.draft));
      expect(ReportStatus.fromString('SUBMITTED'), equals(ReportStatus.submitted));
      expect(ReportStatus.draft.label, equals('Brouillon'));
      expect(ReportStatus.submitted.label, equals("Soumis l'hôpital"));
    });
  });
}
