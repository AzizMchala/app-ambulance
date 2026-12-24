import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../domain/entities/appointment_filter_query.dart';
import '../../domain/entities/appointment_status.dart';
import '../../domain/entities/hospital.dart';
import '../providers/appointment_providers.dart';
import 'appointment_status_style.dart';

class AppointmentFilterSheet extends ConsumerStatefulWidget {
  const AppointmentFilterSheet({
    super.key,
    required this.initialQuery,
    required this.onApply,
    required this.onClear,
    this.isHospitalView = false,
  });

  final AppointmentFilterQuery initialQuery;
  final ValueChanged<AppointmentFilterQuery> onApply;
  final VoidCallback onClear;
  final bool isHospitalView;

  static Future<void> show(
    BuildContext context, {
    required AppointmentFilterQuery initialQuery,
    required ValueChanged<AppointmentFilterQuery> onApply,
    required VoidCallback onClear,
    bool isHospitalView = false,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.hero)),
      ),
      builder: (_) => AppointmentFilterSheet(
        initialQuery: initialQuery,
        onApply: onApply,
        onClear: onClear,
        isHospitalView: isHospitalView,
      ),
    );
  }

  @override
  ConsumerState<AppointmentFilterSheet> createState() => _AppointmentFilterSheetState();
}

class _AppointmentFilterSheetState extends ConsumerState<AppointmentFilterSheet> {
  late AppointmentFilterQuery _query;

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery;
  }

  Future<void> _pickExactDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _query.date ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      locale: const Locale('fr'),
    );
    if (picked != null) {
      setState(() {
        _query = _query.copyWith(date: picked, quickDateFilter: QuickDateFilter.none);
      });
    }
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _query.startDate != null && _query.endDate != null
          ? DateTimeRange(start: _query.startDate!, end: _query.endDate!)
          : null,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      locale: const Locale('fr'),
    );
    if (picked != null) {
      setState(() {
        _query = _query.copyWith(
          startDate: picked.start,
          endDate: picked.end,
          quickDateFilter: QuickDateFilter.none,
          clearDate: false,
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hospitalsAsync = ref.watch(hospitalsListProvider);
    final viewInsets = MediaQuery.of(context).viewInsets;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpace.x5,
            right: AppSpace.x5,
            top: AppSpace.x2,
            bottom: viewInsets.bottom + AppSpace.x6,
          ),
          child: Column(
            children: [
              // Poignée supérieure
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpace.x4),
                  decoration: BoxDecoration(
                    color: c.line,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Titre + Effacer les filtres
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Filtres avancés', style: context.text.headlineSmall),
                  if (!_query.isEmpty)
                    TextButton.icon(
                      onPressed: () {
                        setState(() => _query = const AppointmentFilterQuery());
                        widget.onClear();
                      },
                      icon: const Icon(Icons.clear_all_rounded, size: 18),
                      label: const Text('Tout effacer'),
                    ),
                ],
              ),
              const Divider(),

              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: [
                    // 1. Filtrer par Statut
                    Text('Statut du rendez-vous', style: context.text.titleSmall),
                    const SizedBox(height: AppSpace.x2),
                    Wrap(
                      spacing: AppSpace.x2,
                      runSpacing: AppSpace.x2,
                      children: [
                        ChoiceChip(
                          label: const Text('Tous'),
                          selected: _query.status == null,
                          onSelected: (_) => setState(() => _query = _query.copyWith(clearStatus: true)),
                          showCheckmark: false,
                        ),
                        ...AppointmentStatus.values.map((s) {
                          final isSelected = _query.status == s;
                          return ChoiceChip(
                            label: Text(s.label),
                            selected: isSelected,
                            onSelected: (_) => setState(() => _query = _query.copyWith(status: s)),
                            selectedColor: c.action,
                            labelStyle: TextStyle(
                              color: isSelected ? c.onAction : c.ink,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                            ),
                            showCheckmark: false,
                          );
                        }),
                      ],
                    ),

                    const SizedBox(height: AppSpace.x6),

                    // 2. Filtres de Date Rapides
                    Text('Période / Date', style: context.text.titleSmall),
                    const SizedBox(height: AppSpace.x2),
                    Wrap(
                      spacing: AppSpace.x2,
                      runSpacing: AppSpace.x2,
                      children: QuickDateFilter.values.map((q) {
                        final isSelected = _query.quickDateFilter == q && _query.date == null && _query.startDate == null;
                        return ChoiceChip(
                          label: Text(q.label),
                          selected: isSelected,
                          onSelected: (_) => setState(() {
                            _query = _query.copyWith(
                              quickDateFilter: q,
                              clearDate: q == QuickDateFilter.none,
                            );
                          }),
                          showCheckmark: false,
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: AppSpace.x3),

                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickExactDate,
                            icon: const Icon(Icons.event_outlined, size: 18),
                            label: Text(
                              _query.date != null ? Formatters.date(_query.date!) : 'Date exacte',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpace.x2),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDateRange,
                            icon: const Icon(Icons.date_range_outlined, size: 18),
                            label: Text(
                              _query.startDate != null && _query.endDate != null
                                  ? '${Formatters.date(_query.startDate!)} - ${Formatters.date(_query.endDate!)}'
                                  : 'Plage de dates',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpace.x6),

                    // 3. Filtrer par Hôpital
                    if (!widget.isHospitalView) ...[
                      Text('Établissement hospitalier', style: context.text.titleSmall),
                      const SizedBox(height: AppSpace.x2),
                      switch (hospitalsAsync) {
                        AsyncData<List<Hospital>>(:final value) => DropdownButtonFormField<Hospital?>(
                            initialValue: value.cast<Hospital?>().firstWhere(
                                  (h) => h?.id == _query.hospitalId,
                                  orElse: () => null,
                                ),
                            isExpanded: true,
                            decoration: const InputDecoration(
                              hintText: 'Tous les hôpitaux',
                              prefixIcon: Icon(Icons.local_hospital_outlined),
                            ),
                            items: [
                              const DropdownMenuItem<Hospital?>(
                                value: null,
                                child: Text('Tous les hôpitaux'),
                              ),
                              ...value.map(
                                (h) => DropdownMenuItem<Hospital?>(
                                  value: h,
                                  child: Text('${h.name} (${h.department})'),
                                ),
                              ),
                            ],
                            onChanged: (h) {
                              setState(() => _query = _query.copyWith(
                                    hospitalId: h?.id,
                                    clearHospital: h == null,
                                  ));
                            },
                          ),
                        _ => const SizedBox.shrink(),
                      },
                      const SizedBox(height: AppSpace.x6),
                    ],

                    // 4. Filtrer par Service Médical
                    Text('Service médical', style: context.text.titleSmall),
                    const SizedBox(height: AppSpace.x2),
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Ex. Cardiologie, Pédiatrie, Pneumologie...',
                        prefixIcon: Icon(Icons.medical_information_outlined),
                      ),
                      controller: TextEditingController(text: _query.department ?? '')
                        ..selection = TextSelection.collapsed(offset: (_query.department ?? '').length),
                      onChanged: (val) {
                        _query = _query.copyWith(department: val, clearDepartment: val.trim().isEmpty);
                      },
                    ),

                    const SizedBox(height: AppSpace.x6),

                    // 5. Options de Tri
                    Text('Trier par', style: context.text.titleSmall),
                    const SizedBox(height: AppSpace.x2),
                    DropdownButtonFormField<String>(
                      initialValue: '${_query.sortBy}_${_query.sortOrder}',
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.sort_rounded),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'createdAt_DESC',
                          child: Text('Date de création (Plus récent d\'abord)'),
                        ),
                        DropdownMenuItem(
                          value: 'createdAt_ASC',
                          child: Text('Date de création (Plus ancien d\'abord)'),
                        ),
                        DropdownMenuItem(
                          value: 'appointmentDate_ASC',
                          child: Text('Date du RDV (Chronologique croissant)'),
                        ),
                        DropdownMenuItem(
                          value: 'appointmentDate_DESC',
                          child: Text('Date du RDV (Chronologique décroissant)'),
                        ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          final parts = val.split('_');
                          setState(() {
                            _query = _query.copyWith(sortBy: parts[0], sortOrder: parts[1]);
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpace.x4),

              // Bouton Appliquer
              AppButton(
                label: 'Appliquer les filtres',
                onPressed: () {
                  widget.onApply(_query);
                  Navigator.of(context).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
