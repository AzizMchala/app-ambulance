import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/theme/widgets.dart';

@immutable
class MedicationReminder {
  const MedicationReminder({
    required this.id,
    required this.name,
    required this.dosage,
    required this.timeSlot,
    required this.note,
    this.takenToday = false,
  });

  final String id;
  final String name;
  final String dosage;
  final String timeSlot;
  final String note;
  final bool takenToday;

  MedicationReminder copyWith({bool? takenToday}) => MedicationReminder(
        id: id,
        name: name,
        dosage: dosage,
        timeSlot: timeSlot,
        note: note,
        takenToday: takenToday ?? this.takenToday,
      );
}

class MedicationRemindersNotifier extends Notifier<List<MedicationReminder>> {
  @override
  List<MedicationReminder> build() => const [
        MedicationReminder(
          id: 'med-1',
          name: 'Kardegic',
          dosage: '75 mg — 1 sachet',
          timeSlot: '08:00 • Matin',
          note: 'Pendant ou juste après le petit-déjeuner',
          takenToday: true,
        ),
        MedicationReminder(
          id: 'med-2',
          name: 'Ventoline',
          dosage: '100 µg — Si besoin',
          timeSlot: '13:00 • Midi',
          note: 'À garder sur soi en cas de gêne respiratoire',
          takenToday: false,
        ),
        MedicationReminder(
          id: 'med-3',
          name: 'Atorvastatine',
          dosage: '20 mg — 1 comprimé',
          timeSlot: '20:30 • Soir',
          note: 'Avec un verre d\'eau',
          takenToday: false,
        ),
      ];

  void toggleTaken(String id) {
    state = [
      for (final m in state)
        if (m.id == id) m.copyWith(takenToday: !m.takenToday) else m,
    ];
  }

  void add(MedicationReminder item) {
    state = [item, ...state];
  }
}

final medicationRemindersProvider = NotifierProvider<MedicationRemindersNotifier, List<MedicationReminder>>(
  MedicationRemindersNotifier.new,
);

/// Onglet « Rappels de médicaments » : suivi quotidien et ajout de rappels.
class MedicationRemindersTab extends ConsumerWidget {
  const MedicationRemindersTab({super.key});

  Future<void> _openAddSheet(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final dosageCtrl = TextEditingController();
    final timeCtrl = TextEditingController(text: '12:30 • Midi');
    final noteCtrl = TextEditingController(text: 'Après le repas');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 8,
            bottom: MediaQuery.viewInsetsOf(sheetCtx).bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Nouveau rappel médicament', style: context.text.headlineSmall),
              const SizedBox(height: 14),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nom du médicament'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: dosageCtrl,
                decoration: const InputDecoration(labelText: 'Dosage (ex. 500 mg — 1 comprimé)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: timeCtrl,
                decoration: const InputDecoration(labelText: 'Horaire (ex. 08:00 • Matin)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteCtrl,
                decoration: const InputDecoration(labelText: 'Instruction'),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Enregistrer le rappel',
                onPressed: () {
                  if (nameCtrl.text.trim().isEmpty) return;
                  NajdHaptics.loginTap();
                  ref.read(medicationRemindersProvider.notifier).add(
                        MedicationReminder(
                          id: 'med-${DateTime.now().millisecondsSinceEpoch}',
                          name: nameCtrl.text.trim(),
                          dosage: dosageCtrl.text.trim().isEmpty ? '1 prise' : dosageCtrl.text.trim(),
                          timeSlot: timeCtrl.text.trim(),
                          note: noteCtrl.text.trim(),
                        ),
                      );
                  Navigator.of(sheetCtx).pop();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final list = ref.watch(medicationRemindersProvider);
    final takenCount = list.where((m) => m.takenToday).length;
    final progress = list.isEmpty ? 0.0 : takenCount / list.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppColors.headerGradient(brightness),
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(color: c.action, shape: BoxShape.circle),
                          child: const Icon(Icons.medication_rounded, color: Colors.white),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Rappels de médicaments',
                                style: context.text.titleLarge!.copyWith(color: c.ink),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "$takenCount sur ${list.length} pris aujourd'hui",
                                style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                              ),
                            ],
                          ),
                        ),
                        AppButton(
                          label: 'Ajouter',
                          icon: Icons.add_rounded,
                          compact: true,
                          expand: false,
                          onPressed: () => _openAddSheet(context, ref),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 7,
                        backgroundColor: c.surface.withValues(alpha: 0.55),
                        color: c.action,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.x5),
              ...list.map(
                (med) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    color: med.takenToday ? c.successTint.withValues(alpha: 0.45) : c.surfaceSunken,
                    borderSide: BorderSide(color: med.takenToday ? c.success.withValues(alpha: 0.4) : c.line),
                    onTap: () {
                      NajdHaptics.loginTap();
                      ref.read(medicationRemindersProvider.notifier).toggleTaken(med.id);
                    },
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: med.takenToday ? c.success : c.actionTint,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            med.takenToday ? Icons.check_rounded : Icons.schedule_rounded,
                            color: med.takenToday ? Colors.white : c.action,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      med.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.titleMedium!.copyWith(
                                        fontWeight: FontWeight.w700,
                                        decoration: med.takenToday ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      med.timeSlot,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.labelMedium!.copyWith(
                                        color: med.takenToday ? c.success : c.action,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(med.dosage, style: context.text.bodyMedium!.copyWith(color: c.ink)),
                              if (med.note.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(med.note, style: context.text.bodySmall),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
