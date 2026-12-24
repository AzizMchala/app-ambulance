import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/widgets/loading_indicator.dart';
import '../../../../core/widgets/error_state_view.dart';
import '../../../../core/widgets/empty_state_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/telemetry_status_badge.dart';
import '../../../../core/widgets/barometer_status_badge.dart';
import '../providers/report_provider.dart';
import '../../domain/models/intervention_report.dart';

class ReportsListScreen extends ConsumerWidget {
  const ReportsListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(reportListNotifierProvider);
    final notifier = ref.read(reportListNotifierProvider.notifier);

    final filtered = state.reports.where((r) {
      if (state.searchQuery.trim().isEmpty) return true;
      final q = state.searchQuery.toLowerCase();
      return r.interventionId.toLowerCase().contains(q) ||
          r.ambulanceId.toLowerCase().contains(q) ||
          (r.sosId?.toLowerCase().contains(q) ?? false) ||
          (r.patientName?.toLowerCase().contains(q) ?? false) ||
          (r.incidentType?.toLowerCase().contains(q) ?? false) ||
          (r.consciousnessState?.toLowerCase().contains(q) ?? false) ||
          (r.briefDescription?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rapports d\'intervention'),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 4.0),
            child: BarometerStatusBadge(),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 4.0),
            child: TelemetryStatusBadge(),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualiser la liste',
            onPressed: () => notifier.loadReports(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/reports/new'),
        icon: const Icon(Icons.add_task_rounded),
        label: const Text('Nouveau rapport'),
      ),
      body: Column(
        children: [
          // Search & Filter Bar
          Container(
            padding: const EdgeInsets.all(12.0),
            color: Theme.of(context).colorScheme.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: TextField(
                    onChanged: (val) => notifier.updateSearchQuery(val),
                    decoration: const InputDecoration(
                      hintText: 'Rechercher par ID, patient, incident, ambulance...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    children: [
                      _FilterChipItem(
                        label: 'Tous',
                        count: state.reports.length,
                        isSelected: state.statusFilter == null,
                        onSelected: () => notifier.filterByStatus(null),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipItem(
                        label: 'Brouillons',
                        count: state.reports.where((r) => !r.isSubmitted).length,
                        isSelected: state.statusFilter == ReportStatus.draft,
                        onSelected: () => notifier.filterByStatus(ReportStatus.draft),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipItem(
                        label: 'Soumis',
                        count: state.reports.where((r) => r.isSubmitted).length,
                        isSelected: state.statusFilter == ReportStatus.submitted,
                        onSelected: () => notifier.filterByStatus(ReportStatus.submitted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: state.isLoading
                ? const LoadingIndicator(message: 'Chargement des rapports...')
                : state.errorMessage != null
                    ? ErrorStateView(
                        message: state.errorMessage!,
                        onRetry: () => notifier.loadReports(),
                      )
                    : filtered.isEmpty
                        ? EmptyStateView(
                            title: 'Aucun rapport d\'intervention',
                            message: 'Aucun rapport médical ne correspond à vos critères de recherche.',
                            icon: Icons.assignment_outlined,
                            action: ElevatedButton.icon(
                              onPressed: () => context.push('/reports/new'),
                              icon: const Icon(Icons.add),
                              label: const Text('Créer un rapport'),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: filtered.length,
                            separatorBuilder: (ctx, i) => const SizedBox(height: 12),
                            itemBuilder: (ctx, i) {
                              final report = filtered[i];
                              return _ReportCardTile(
                                report: report,
                                onTap: () => context.push('/reports/detail/${report.id}'),
                                onEdit: () => context.push('/reports/edit/${report.id}'),
                                onDelete: () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (c) => AlertDialog(
                                      title: const Text('Supprimer le rapport'),
                                      content: Text('Voulez-vous supprimer le brouillon #${report.interventionId} ?'),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(c, false),
                                          child: const Text('Annuler'),
                                        ),
                                        ElevatedButton(
                                          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                                          onPressed: () => Navigator.pop(c, true),
                                          child: const Text('Supprimer'),
                                        ),
                                      ],
                                    ),
                                  );

                                  if (confirm == true) {
                                    await notifier.deleteReport(report.id);
                                  }
                                },
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final VoidCallback onSelected;

  const _FilterChipItem({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeColor = theme.colorScheme.primary;

    return ChoiceChip(
      showCheckmark: false,
      selected: isSelected,
      onSelected: (_) => onSelected(),
      selectedColor: activeColor,
      backgroundColor: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : theme.colorScheme.onSurface,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
            decoration: BoxDecoration(
              color: isSelected
                  ? Colors.white.withValues(alpha: 0.25)
                  : activeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: isSelected ? Colors.white : activeColor,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportCardTile extends StatelessWidget {
  final InterventionReport report;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ReportCardTile({
    required this.report,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm', 'fr_FR');

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card Header: Intervention ID + Status Badge + Popup Menu
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Icon(
                          Icons.medical_services_rounded,
                          color: Theme.of(context).colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Intervention: ${report.interventionId}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: report.isSubmitted
                        ? StatusBadge.submitted()
                        : StatusBadge.draft(),
                  ),
                  if (!report.isSubmitted)
                    PopupMenuButton<String>(
                      onSelected: (val) {
                        if (val == 'edit') onEdit();
                        if (val == 'delete') onDelete();
                      },
                      itemBuilder: (ctx) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 18),
                              SizedBox(width: 8),
                              Text('Modifier brouillon'),
                            ],
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, color: Colors.red, size: 18),
                              SizedBox(width: 8),
                              Text('Supprimer', style: TextStyle(color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 8),

              // Victim Status Tag (if deceased or critical)
              if (report.isDeceased) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sentiment_very_dissatisfied_rounded, size: 14, color: Colors.red.shade900),
                      const SizedBox(width: 4),
                      Text(
                        report.victimStatus.label,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red.shade900),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
              ],

              // Patient & Incident Classification Row
              if (report.patientName != null || report.incidentType != null) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (report.patientName != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person_rounded, size: 15, color: Colors.blue),
                          const SizedBox(width: 4),
                          Text(
                            report.patientName!,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                    if (report.incidentType != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Text(
                          report.incidentType!,
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.red.shade900),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
              ],

              // Vital Signs Quick Preview (BP, HR, SatO2, Glasgow)
              if (report.bloodPressure != null || report.heartRate != null || report.oxygenSaturation != null) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    if (report.bloodPressure != null)
                      _miniVitalTag('TA', report.bloodPressure!, Colors.blue),
                    if (report.heartRate != null)
                      _miniVitalTag('FC', '${report.heartRate} bpm', Colors.red),
                    if (report.oxygenSaturation != null)
                      _miniVitalTag('SatO2', '${report.oxygenSaturation}%', Colors.teal),
                    if (report.glasgowScore != null)
                      _miniVitalTag('GCS', '${report.glasgowScore}/15', Colors.purple),
                  ],
                ),
                const SizedBox(height: 6),
              ],

              // Ambulance & SOS row
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.airport_shuttle_outlined, size: 16, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(
                        'Ambulance: ${report.ambulanceRegistration ?? report.ambulanceId}',
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                  if (report.sosId != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'SOS: ${report.sosId}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),

              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Date: ${dateFormat.format(report.interventionDate)}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ),
                ],
              ),

              if (report.briefDescription != null) ...[
                const SizedBox(height: 8),
                Text(
                  report.briefDescription!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],

              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (!report.isSubmitted)
                    OutlinedButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: const Text('Modifier brouillon'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: onTap,
                    icon: const Icon(Icons.visibility_rounded, size: 18),
                    label: const Text('Consulter'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 6.0),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _miniVitalTag(String label, String val, MaterialColor color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.shade200),
      ),
      child: Text(
        '$label: $val',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color.shade900),
      ),
    );
  }
}
