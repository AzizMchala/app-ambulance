import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/theme/widgets.dart';

@immutable
class MedicalAppointment {
  const MedicalAppointment({
    required this.id,
    required this.title,
    required this.doctor,
    required this.location,
    required this.dateLabel,
    required this.timeLabel,
    this.confirmed = true,
  });

  final String id;
  final String title;
  final String doctor;
  final String location;
  final String dateLabel;
  final String timeLabel;
  final bool confirmed;

  MedicalAppointment copyWith({bool? confirmed}) => MedicalAppointment(
        id: id,
        title: title,
        doctor: doctor,
        location: location,
        dateLabel: dateLabel,
        timeLabel: timeLabel,
        confirmed: confirmed ?? this.confirmed,
      );
}

class AppointmentsNotifier extends Notifier<List<MedicalAppointment>> {
  @override
  List<MedicalAppointment> build() => const [
        MedicalAppointment(
          id: 'apt-1',
          title: 'Contrôle Cardiologie',
          doctor: 'Dr. Nadia Gharbi',
          location: 'Clinique Les Jasmins, Tunis',
          dateLabel: 'Demain',
          timeLabel: '10:30',
          confirmed: true,
        ),
        MedicalAppointment(
          id: 'apt-2',
          title: 'Bilan sanguin complet',
          doctor: 'Laboratoire Pasteur',
          location: 'Avenue Habib Bourguiba',
          dateLabel: 'Lun. 21 déc.',
          timeLabel: '08:15',
          confirmed: false,
        ),
      ];

  void add(MedicalAppointment item) {
    state = [item, ...state];
  }

  void toggleConfirm(String id) {
    state = [
      for (final a in state)
        if (a.id == id) a.copyWith(confirmed: !a.confirmed) else a,
    ];
  }

  void remove(String id) {
    state = state.where((a) => a.id != id).toList();
  }
}

final appointmentsProvider = NotifierProvider<AppointmentsNotifier, List<MedicalAppointment>>(
  AppointmentsNotifier.new,
);

/// Onglet « Rendez-vous » : suivi et ajout rapide de rendez-vous médicaux.
class AppointmentsTab extends ConsumerWidget {
  const AppointmentsTab({super.key});

  Future<void> _openAddSheet(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final doctorCtrl = TextEditingController();
    final locCtrl = TextEditingController(text: 'Tunis');
    final dateCtrl = TextEditingController(text: 'Cette semaine');
    final timeCtrl = TextEditingController(text: '09:30');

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
              Text('Nouveau rendez-vous', style: context.text.headlineSmall),
              const SizedBox(height: 14),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Motif / Spécialité (ex. Cardiologie)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: doctorCtrl,
                decoration: const InputDecoration(labelText: 'Médecin ou établissement'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: locCtrl,
                decoration: const InputDecoration(labelText: 'Lieu'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: dateCtrl,
                      decoration: const InputDecoration(labelText: 'Date'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: timeCtrl,
                      decoration: const InputDecoration(labelText: 'Heure'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Ajouter le rendez-vous',
                onPressed: () {
                  if (titleCtrl.text.trim().isEmpty) return;
                  NajdHaptics.loginTap();
                  ref.read(appointmentsProvider.notifier).add(
                        MedicalAppointment(
                          id: 'apt-${DateTime.now().millisecondsSinceEpoch}',
                          title: titleCtrl.text.trim(),
                          doctor: doctorCtrl.text.trim().isEmpty ? 'Médecin traitant' : doctorCtrl.text.trim(),
                          location: locCtrl.text.trim().isEmpty ? 'Centre médical' : locCtrl.text.trim(),
                          dateLabel: dateCtrl.text.trim(),
                          timeLabel: timeCtrl.text.trim(),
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
    final list = ref.watch(appointmentsProvider);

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
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: c.action, shape: BoxShape.circle),
                      child: const Icon(Icons.calendar_month_rounded, color: Colors.white),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Mes rendez-vous', style: context.text.titleLarge!.copyWith(color: c.ink)),
                          const SizedBox(height: 2),
                          Text(
                            '${list.length} consultation(s) planifiée(s)',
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
              ),
              const SizedBox(height: AppSpace.x5),
              ...list.map(
                (apt) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppCard(
                    color: c.surfaceSunken,
                    borderSide: BorderSide(color: c.line),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StatusPill(
                              label: apt.confirmed ? 'Confirmé' : 'À confirmer',
                              tone: apt.confirmed ? StatusTone.success : StatusTone.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${apt.dateLabel} • ${apt.timeLabel}',
                                textAlign: TextAlign.end,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelMedium!.copyWith(
                                  color: c.action,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(apt.title, style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(apt.doctor, style: context.text.bodyMedium!.copyWith(color: c.inkSoft)),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(Icons.place_outlined, size: 16, color: c.inkMuted),
                            const SizedBox(width: 4),
                            Expanded(child: Text(apt.location, style: context.text.bodySmall)),
                            TextButton(
                              onPressed: () {
                                NajdHaptics.loginTap();
                                ref.read(appointmentsProvider.notifier).toggleConfirm(apt.id);
                              },
                              child: Text(apt.confirmed ? 'En attente' : 'Confirmer'),
                            ),
                          ],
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
