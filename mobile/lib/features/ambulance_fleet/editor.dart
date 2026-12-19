import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'repository.dart';
import 'ambulance_image.dart';
import 'voice_interview.dart';

class FleetEditor extends ConsumerStatefulWidget {
  const FleetEditor(
    this.title,
    this.action,
    this.initial, {
    this.choices = const {},
    this.warning,
    super.key,
  });
  final String title, action;
  final Item initial;
  final String? warning;
  final Map<String, Map<Object, String>> choices;
  @override
  ConsumerState<FleetEditor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<FleetEditor> {
  final form = GlobalKey<FormState>();
  int revision = 0;
  Future<void> dictate() async {
    FocusScope.of(context).unfocus();
    final answers = await showDialog<Item>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const VoiceInterview(),
    );
    if (!mounted || answers == null || answers.isEmpty) return;
    setState(() {
      for (final key in answers.keys) {
        if (values.containsKey(key)) values[key] = answers[key];
      }
      revision++;
      dirty = true;
      error = null;
    });
  }

  late final Item values = {...widget.initial};
  bool busy = false, dirty = false;
  String? error;
  static const labels = {
    'odometer': 'Kilométrage au compteur (km)',
    'fuelLevel': 'Niveau du réservoir (%)',
    'litres': 'Volume ajouté (L)',
    'amount': 'Montant total (TND)',
    'dueKm': 'Échéance kilométrique (km)',
    'dueDate': 'Date d’échéance',
    'registration': 'Immatriculation',
    'label': 'Nom du véhicule',
    'vehicleType': 'Niveau de médicalisation',
    'governorate': 'Gouvernorat de rattachement',
    'teamId': 'Équipe médicale',
    'userId': 'Ambulancier',
    'sosId': 'Demande acceptée',
    'status': 'État',
    'professionalId': 'Identifiant professionnel',
    'qualification': 'Grade',
    'reason': 'Motif du refus',
    'name': 'Équipement',
    'quantity': 'Quantité',
    'operational': 'Opérationnel',
    'checkedAt': 'Dernier contrôle (facultatif)',
    'startAt': 'Début',
    'endAt': 'Fin',
    'note': 'Note (facultative)',
  };

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final body = {...values};
    if (widget.action == 'logbook') {
      for (final k in numeric.keys) {
        if (body.containsKey(k)) body[k] = parseNumber(k, body[k]?.toString());
      }
      if (body.containsKey('dueDate') &&
          body['dueDate'] == null &&
          body['dueKm'] == null) {
        setState(() => error = 'Indiquez une date ou un kilométrage.');
        return;
      }
    }
    if (body.containsKey('quantity')) {
      body['quantity'] = int.parse(body['quantity'].toString());
    }
    if (body['teamId'] == -1) body['teamId'] = null;
    if (body.containsKey('startAt') &&
        !DateTime.parse(
          body['startAt'] as String,
        ).isBefore(DateTime.parse(body['endAt'] as String))) {
      setState(() => error = 'La fin doit suivre le début.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final id = await ref.read(fleetRepository).send(widget.action, body);
      if (!mounted) return;
      ref.invalidate(fleetData);
      Navigator.pop(context, id);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = problem(e);
        });
      }
    }
  }

  Future<void> leave() async {
    if (busy) return;
    final ok =
        !dirty ||
        await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Abandonner la saisie ?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Continuer'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Abandonner'),
                  ),
                ],
              ),
            ) ==
            true;
    if (ok && mounted) Navigator.pop(context);
  }

  Future<void> pick(String key) async {
    final old = values[key] == null
        ? DateTime.now()
        : DateTime.parse(values[key] as String).toLocal();
    final date = await showDatePicker(
      context: context,
      initialDate: old,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    if (key == 'dueDate') {
      setState(() {
        dirty = true;
        values[key] = date.toIso8601String().substring(0, 10);
      });
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(old),
    );
    if (time == null || !mounted) return;
    setState(() {
      dirty = true;
      values[key] = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ).toUtc().toIso8601String();
    });
  }

  bool get noAgents => widget.choices['userId']?.isEmpty == true;

  Future<void> addAgent() async {
    final id = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FleetEditor('Ajouter un ambulancier', 'createAndAssign', {
        'id': values['id'],
        'version': values['version'],
        if (values['teamId'] != -1) 'teamId': values['teamId'],
        'name': '',
        'professionalId': '',
        'qualification': null,
        'approved': true,
      }),
    );
    if (mounted && id != null) Navigator.pop(context, id);
  }

  List<Widget> memberFields() {
    final members = values.rows('members');
    const roles = [
      'Infirmier',
      'Médecin',
      'Chirurgien',
      'Anesthésiste',
      'Secouriste',
      'Sage-femme',
      'Aide-soignant',
    ];
    return [
      for (final m in members)
        Container(
          key: ObjectKey(m),
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.medical_services_outlined, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Membre ${members.indexOf(m) + 1}')),
                  IconButton(
                    tooltip: 'Retirer le membre',
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: members.length == 1
                        ? null
                        : () => setState(() {
                            dirty = true;
                            members.remove(m);
                          }),
                  ),
                ],
              ),
              TextFormField(
                initialValue: m['name'] as String?,
                decoration: const InputDecoration(
                  labelText: 'Nom complet',
                  counterText: '',
                ),
                maxLength: 120,
                onChanged: (v) {
                  dirty = true;
                  m['name'] = v;
                },
                validator: (v) {
                  final name = (v ?? '').trim().toLowerCase();
                  if (name.isEmpty) return 'Champ requis';
                  if (members.any(
                    (other) =>
                        other != m &&
                        other['name'].toString().trim().toLowerCase() == name,
                  )) {
                    return 'Nom déjà ajouté';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Fonction'),
                initialValue: roles.contains(m['specialty'])
                    ? m['specialty'] as String
                    : 'Autre',
                items: [
                  for (final role in [...roles, 'Autre'])
                    DropdownMenuItem(value: role, child: Text(role)),
                ],
                onChanged: (v) => setState(() {
                  dirty = true;
                  m['specialty'] = v == 'Autre' ? '' : v;
                }),
              ),
              if (!roles.contains(m['specialty']))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: TextFormField(
                    initialValue: m['specialty'] as String?,
                    decoration: const InputDecoration(
                      labelText: 'Préciser la fonction',
                    ),
                    maxLength: 60,
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Champ requis' : null,
                    onChanged: (v) {
                      dirty = true;
                      m['specialty'] = v;
                    },
                  ),
                ),
            ],
          ),
        ),
      TextButton.icon(
        onPressed: members.length >= 30
            ? null
            : () => setState(() {
                dirty = true;
                members.add({'name': '', 'specialty': 'Infirmier'});
              }),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Ajouter un membre'),
      ),
    ];
  }

  static const numeric = {
    'odometer': 9999999,
    'dueKm': 9999999,
    'fuelLevel': 100,
    'litres': 99999.999,
    'amount': 9999999.999,
  };
  bool decimal(String k) => k == 'litres' || k == 'amount';
  num? parseNumber(String k, String? raw) {
    final value = (raw ?? '').trim().replaceAll(',', '.');
    final pattern = decimal(k)
        ? RegExp(r'^\d+(?:\.\d{1,3})?$')
        : RegExp(r'^\d+$');
    return pattern.hasMatch(value) ? num.tryParse(value) : null;
  }

  Widget field(String key) {
    final title = widget.action == 'team' && key == 'name'
        ? 'Nom de l’équipe'
        : widget.action == 'availability' && key == 'reason'
        ? 'Panne ou intervention prévue'
        : [
                'createAndAssign',
                'createDriver',
                'profile',
              ].contains(widget.action) &&
              key == 'name'
        ? 'Nom complet'
        : labels[key]!;
    final current = values[key];
    final choices = key == 'qualification'
        ? const <Object, String>{'Supérieur': 'Supérieur', 'Moyen': 'Moyen'}
        : widget.choices[key];
    void change(dynamic v) {
      dirty = true;
      values[key] = v;
    }

    if (key == 'dueDate') {
      return OutlinedButton.icon(
        onPressed: () => pick(key),
        icon: const Icon(Icons.event_outlined),
        label: Text(
          current == null
              ? title
              : MaterialLocalizations.of(
                  context,
                ).formatMediumDate(DateTime.parse(current as String)),
        ),
      );
    }
    if (numeric.containsKey(key)) {
      final optional =
          key == 'dueKm' || (key == 'fuelLevel' && values['kind'] == 'reading');
      return TextFormField(
        initialValue: current?.toString(),
        keyboardType: TextInputType.numberWithOptions(decimal: decimal(key)),
        decoration: InputDecoration(
          labelText: title,
          helperText: optional
              ? 'Facultatif'
              : key == 'fuelLevel'
              ? 'Niveau après le ravitaillement'
              : null,
        ),
        onChanged: change,
        validator: (raw) {
          if (optional && (raw ?? '').trim().isEmpty) return null;
          final value = parseNumber(key, raw);
          if (value == null ||
              value > numeric[key]! ||
              ((key == 'litres' || key == 'dueKm') && value == 0)) {
            return 'Valeur incorrecte';
          }
          if (key == 'odometer' &&
              value < (widget.initial['odometer'] as int? ?? 0)) {
            return 'Inférieur au dernier relevé';
          }
          return null;
        },
      );
    }
    if (choices != null) {
      final optionalDriver =
          key == 'userId' &&
          (widget.choices.containsKey('teamId') ||
              widget.initial['userId'] != null);
      return DropdownButtonFormField<Object>(
        key: optionalDriver ? ValueKey(current) : null,
        decoration: InputDecoration(
          labelText: optionalDriver ? 'Ambulancier (facultatif)' : title,
          suffixIcon: optionalDriver && current != null
              ? IconButton(
                  tooltip: 'Retirer l’ambulancier',
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => change(null)),
                )
              : null,
        ),
        isExpanded: true,
        initialValue: choices.containsKey(current) ? current as Object? : null,
        items: [
          for (final e in choices.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: optionalDriver ? (v) => setState(() => change(v)) : change,
        validator: (v) =>
            !optionalDriver && v == null ? 'Choix obligatoire' : null,
      );
    }
    if (current is bool) {
      return SwitchListTile(
        title: Text(title),
        value: current,
        onChanged: (v) => setState(() => change(v)),
      );
    }
    if (key.endsWith('At')) {
      return FormField<String>(
        key: ValueKey('$key$current'),
        initialValue: current as String?,
        validator: (v) =>
            v == null && key != 'checkedAt' ? 'Date requise' : null,
        builder: (s) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          subtitle: Text(s.errorText ?? localTime(current)),
          leading: const Icon(Icons.event_outlined),
          onTap: () => pick(key),
          trailing: key == 'checkedAt' && current != null
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () => setState(() => change(null)),
                )
              : null,
        ),
      );
    }
    return TextFormField(
      initialValue: current?.toString(),
      maxLength: widget.action == 'team'
          ? 80
          : key == 'reason'
          ? 255
          : null,
      maxLines: widget.action == 'availability' && key == 'reason' ? 3 : 1,
      decoration: InputDecoration(labelText: title),
      onChanged: change,
      keyboardType: key == 'quantity'
          ? TextInputType.number
          : TextInputType.text,
      validator: (s) {
        final n = int.tryParse(s ?? '') ?? 0;
        if (key == 'quantity' && (n < 1 || n > 999)) return 'De 1 à 999';
        if ((s ?? '').trim().isEmpty && key != 'note') {
          return 'Champ requis';
        }
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) => PopScope<int>(
    canPop: false,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) leave();
    },
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: SizedBox(
        width: 440,
        child: AbsorbPointer(
          absorbing: busy,
          child: Form(
            key: form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.action == 'vehicle') ...[
                  if (widget.initial['id'] == null) ...[
                    FilledButton.tonalIcon(
                      onPressed: dictate,
                      icon: const Icon(Icons.mic_rounded),
                      label: const Text('Ajouter par la voix'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  AmbulanceImage(
                    bodyStyle: values['bodyStyle'] as String? ?? 'VAN',
                    height: MediaQuery.sizeOf(context).height < 670 ? 104 : 146,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Type de véhicule',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final style in bodyStyles.entries)
                        ChoiceChip(
                          label: Text(style.value),
                          selected: values['bodyStyle'] == style.key,
                          onSelected: (selected) {
                            if (selected) {
                              setState(() {
                                values['bodyStyle'] = style.key;
                                dirty = true;
                              });
                            }
                          },
                        ),
                    ],
                  ),
                ],
                if (widget.warning != null) Text(widget.warning!),
                if (noAgents && widget.action == 'assign')
                  const Text(
                    'Aucun ambulancier approuvé n’est libre. Vous pouvez enregistrer l’équipe et ajouter un ambulancier plus tard.',
                  ),
                for (final k in values.keys)
                  if (labels.containsKey(k) &&
                      !(noAgents && k == 'userId') &&
                      (!['status', 'userId', 'sosId', 'teamId'].contains(k) ||
                          widget.choices.containsKey(k)))
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: KeyedSubtree(
                        key: ValueKey((revision, k)),
                        child: field(k),
                      ),
                    ),
                if (widget.action == 'team') ...memberFields(),
                if (widget.choices.containsKey('teamId') &&
                    widget.choices['teamId']!.length == 1)
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Aucune équipe libre. Créez une équipe dans Équipe ou libérez une équipe déjà affectée.',
                    ),
                  ),
                if (widget.action == 'assign' &&
                    widget.initial['userId'] == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: OutlinedButton.icon(
                      onPressed: addAgent,
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Ajouter un ambulancier'),
                    ),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : leave,
          child: Text(
            widget.warning == null ||
                    ['createAndAssign', 'createDriver'].contains(widget.action)
                ? 'Annuler'
                : 'Conserver',
          ),
        ),
        FilledButton(
          style: ['deleteProfile', 'deleteTeam'].contains(widget.action)
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                  foregroundColor: Theme.of(context).colorScheme.onError,
                )
              : null,
          onPressed: busy ? null : save,
          child: Text(
            busy
                ? 'En cours…'
                : ['deleteProfile', 'deleteTeam'].contains(widget.action)
                ? 'Supprimer définitivement'
                : widget.action == 'approve' && values['approved'] == false
                ? 'Confirmer le refus'
                : widget.action == 'createDriver'
                ? 'Approuver et ajouter'
                : widget.action == 'createAndAssign'
                ? 'Approuver et affecter'
                : widget.warning == null
                ? 'Enregistrer'
                : 'Confirmer',
          ),
        ),
      ],
    ),
  );
}
