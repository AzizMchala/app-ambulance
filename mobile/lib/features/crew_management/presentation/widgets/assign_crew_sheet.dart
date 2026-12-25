import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/crew_repository.dart';
import '../../domain/crew.dart';

/// Choix des membres d'une ambulance. Ceux d'une autre ambulance sont visibles mais verrouillés.
class AssignCrewSheet extends ConsumerStatefulWidget {
  const AssignCrewSheet({super.key, required this.ambulance, required this.members});

  final CrewAmbulance ambulance;
  final List<CrewMember> members;

  @override
  ConsumerState<AssignCrewSheet> createState() => _AssignCrewSheetState();
}

class _AssignCrewSheetState extends ConsumerState<AssignCrewSheet> {
  late final Set<String> _selected = {
    for (final m in widget.members)
      if (m.ambulanceId == widget.ambulance.id) m.id,
  };
  bool _saving = false;
  AppFailure? _failure;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await ref.read(crewRepositoryProvider).assign(widget.ambulance.id, _selected.toList());
      if (mounted) Navigator.of(context).pop(true);
    } on AppFailure catch (f) {
      if (mounted) setState(() => _failure = f);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .82),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Équipe de ${widget.ambulance.label}', style: context.text.headlineSmall),
              Text(widget.ambulance.registration, style: context.text.bodyMedium),
              const SizedBox(height: AppSpace.x3),
              if (failure != null) ...[
                InlineNotice(tone: NoticeTone.danger, message: failureMessage(AppLocalizations.of(context), failure)),
                const SizedBox(height: AppSpace.x3),
              ],
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (widget.members.isEmpty)
                      Text('L’annuaire est vide. L’hôpital doit y ajouter des membres.', style: context.text.bodyMedium),
                    for (final m in widget.members)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: _selected.contains(m.id),
                        onChanged: m.isAssigned && m.ambulanceId != widget.ambulance.id
                            ? null
                            : (on) => setState(() => on! ? _selected.add(m.id) : _selected.remove(m.id)),
                        title: Text(m.fullName),
                        subtitle: Text(
                          m.isAssigned && m.ambulanceId != widget.ambulance.id
                              ? '${m.role.label} · déjà sur ${m.ambulanceRegistration}'
                              : m.role.label,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.x4),
              AppButton(label: 'Enregistrer l’équipe', loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
