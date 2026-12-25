import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/report_repository.dart';
import '../../domain/intervention_report.dart';

/// Rédaction d'un rapport, en quatre étapes.
///
/// Aucune constante n'est préremplie : une valeur affichée a été mesurée et saisie.
/// Seuls les horaires et l'équipe, connus du serveur, sont repris de la mission.
class ReportFormScreen extends ConsumerStatefulWidget {
  const ReportFormScreen({super.key, this.mission, this.reportId}) : assert(mission != null || reportId != null);

  final ReportableMission? mission;
  final String? reportId;

  @override
  ConsumerState<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends ConsumerState<ReportFormScreen> {
  static const _steps = ['Patient', 'Bilan', 'Soins', 'Horaires'];

  final _controllers = <String, TextEditingController>{};
  final _numbers = <String>{};
  final _scroll = ScrollController();
  Map<String, Object?>? _data;
  late String? _id = widget.reportId;
  int _step = 0;
  bool _saving = false;
  bool _dirty = false;
  Map<String, String> _errors = const {};

  @override
  void initState() {
    super.initState();
    _data = widget.mission == null ? null : {...widget.mission!.prefill, 'victimStatus': 'ALIVE'};
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Map<String, Object?> get _values => _data!;
  bool get _deceased => _values['victimStatus'] != 'ALIVE';

  void _set(String key, Object? value) => setState(() {
    _values[key] = value;
    _dirty = true;
    _errors = {..._errors}..remove(key);
  });

  /// Lit les champs texte. Un nombre illisible devient une erreur, jamais une valeur vide silencieuse.
  bool _collect() {
    final errors = <String, String>{};
    for (final MapEntry(:key, value: controller) in _controllers.entries) {
      final text = controller.text.trim();
      if (text.isEmpty) {
        _values[key] = null;
      } else if (_numbers.contains(key)) {
        final number = num.tryParse(text.replaceAll(',', '.'));
        if (number == null) errors[key] = 'Nombre attendu';
        _values[key] = number;
      } else {
        _values[key] = text;
      }
    }
    setState(() => _errors = errors);
    if (errors.isNotEmpty) _showFirstError(errors);
    return errors.isEmpty;
  }

  static const _stepOf = {
    1: {
      'consciousnessState', 'pupilsState', 'airwayStatus', 'painScoreEVA', 'bloodPressure', 'heartRate', //
      'oxygenSaturation', 'glasgowScore', 'bloodGlucose', 'temperature',
    },
    2: {
      'briefDescription', 'observations', 'actionsPerformed', 'medicationsAdministered', 'destinationHospital', //
      'receivingUnit', 'patientCondition', 'outcome', 'additionalComments',
    },
    3: {
      'crewMembersSummary', 'departureTime', 'arrivalPatientTime', 'patientPickupTime', 'hospitalArrivalTime', //
      'completionTime',
    },
  };

  void _showFirstError(Map<String, String> errors) {
    final steps = [
      for (final key in errors.keys)
        _stepOf.entries.where((e) => e.value.contains(key)).firstOrNull?.key ?? 0,
    ]..sort();
    _goTo(steps.first);
    AppFeedback.toast(context, 'Vérifiez les champs signalés.', error: true);
  }

  void _goTo(int step) {
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _save({required bool submit}) async {
    if (!_collect()) return;
    if (submit) {
      final ok = await AppFeedback.confirm(
        context,
        title: 'Transmettre le rapport ?',
        body: _deceased
            ? 'Ce rapport contient un constat de décès. Une fois transmis, il ne pourra plus être modifié.'
            : 'Une fois transmis à l’hôpital, il ne pourra plus être modifié.',
        confirmLabel: 'Transmettre',
        cancelLabel: 'Relire',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref.read(reportRepositoryProvider).save(_id, _values, submit: submit);
      _id = saved.id;
      _dirty = false;
      ref.invalidate(reportListProvider);
      ref.invalidate(pendingMissionsProvider);
      ref.invalidate(reportProvider(saved.id));
      if (!mounted) return;
      AppFeedback.toast(context, submit ? 'Rapport transmis à l’hôpital.' : 'Brouillon enregistré.');
      context.pop();
    } on ValidationFailure catch (f) {
      if (!mounted) return;
      setState(() => _errors = f.fields);
      _showFirstError(f.fields);
    } on AppFailure catch (f) {
      if (mounted) AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), f), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _leave() async {
    final ok = await AppFeedback.confirm(
      context,
      title: 'Quitter sans enregistrer ?',
      body: 'Les informations saisies depuis le dernier enregistrement seront perdues.',
      confirmLabel: 'Quitter',
      cancelLabel: 'Continuer la rédaction',
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _dirty = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pop();
    });
  }

  // ---------------------------------------------------------------- Champs

  Widget _text(String key, String label, {int lines = 1, String? hint, String? unit, bool number = false}) {
    if (number) _numbers.add(key);
    final initial = _values[key];
    final controller = _controllers.putIfAbsent(
      key,
      () => TextEditingController(text: initial == null ? '' : '$initial'),
    );
    return TextField(
      key: ValueKey(key),
      controller: controller,
      minLines: lines,
      maxLines: lines == 1 ? 1 : lines + 3,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : (lines > 1 ? TextInputType.multiline : null),
      textCapitalization: number ? TextCapitalization.none : TextCapitalization.sentences,
      onChanged: (_) {
        if (!_dirty || _errors.containsKey(key)) {
          setState(() {
            _dirty = true;
            _errors = {..._errors}..remove(key);
          });
        }
      },
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: unit,
        errorText: _errors[key],
        errorMaxLines: 3,
        alignLabelWithHint: lines > 1,
      ),
    );
  }

  Widget _choice(String key, String label, List<String> options) {
    final current = _values[key] as String?;
    return DropdownButtonFormField<String?>(
      key: ValueKey(key),
      initialValue: current,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, errorText: _errors[key]),
      items: [
        const DropdownMenuItem(child: Text('Non renseigné')),
        for (final o in {...options, ?current}) DropdownMenuItem(value: o, child: Text(o)),
      ],
      onChanged: (v) => _set(key, v),
    );
  }

  Widget _time(String key, String label) {
    final raw = _values[key] as String?;
    final value = raw == null ? null : DateTime.parse(raw).toLocal();
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: () async {
        final base = value ?? DateTime.now();
        final day = await showDatePicker(
          context: context,
          initialDate: base,
          firstDate: DateTime(2020),
          lastDate: DateTime.now().add(const Duration(days: 1)),
        );
        if (day == null || !mounted) return;
        final hour = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(base));
        if (hour == null) return;
        _set(key, DateTime(day.year, day.month, day.day, hour.hour, hour.minute).toUtc().toIso8601String());
      },
      child: InputDecorator(
        isEmpty: value == null,
        decoration: InputDecoration(
          labelText: label,
          errorText: _errors[key],
          suffixIcon: const Icon(Icons.schedule_rounded),
        ),
        child: value == null ? null : Text('${Formatters.time(value)}, ${Formatters.date(value)}'),
      ),
    );
  }

  Widget _switch(String key, String label) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: context.text.titleMedium),
    value: _values[key] == true,
    onChanged: (v) => _set(key, v),
  );

  Widget _pair(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: AppSpace.x3),
      Expanded(child: b),
    ],
  );

  List<Widget> _fields() => switch (_step) {
    0 => [
      _text('patientName', 'Nom du patient'),
      _pair(
        _text('patientAge', 'Âge', unit: 'ans', number: true),
        _choice('patientGender', 'Genre', ReportChoices.genders),
      ),
      _text('medicalHistory', 'Antécédents et allergies', lines: 2),
      _choice('incidentType', 'Motif', ReportChoices.incidents),
      _choice('emergencyLevel', 'Priorité', ReportChoices.emergencyLevels),
      DropdownButtonFormField<String>(
        initialValue: _values['victimStatus'] as String?,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'État de la victime'),
        items: [for (final s in VictimStatus.values) DropdownMenuItem(value: s.code, child: Text(s.label))],
        onChanged: (v) => _set('victimStatus', v),
      ),
      if (_deceased) ...[
        const SectionLabel('Constat de décès'),
        _text('deathConfirmedByDoctor', 'Médecin ayant constaté le décès'),
        _time('deathConfirmationTime', 'Heure du constat'),
        _switch('policeNotified', 'Police avisée'),
        _switch('medicoLegalObstacle', 'Obstacle médico-légal'),
        _text('bodyDestination', 'Destination du corps'),
      ],
    ],
    1 => [
      _choice('consciousnessState', 'Conscience', ReportChoices.consciousness),
      _choice('pupilsState', 'Pupilles', ReportChoices.pupils),
      _choice('airwayStatus', 'Voies aériennes', ReportChoices.airways),
      const SectionLabel('Constantes mesurées'),
      _pair(
        _text('bloodPressure', 'Tension', hint: '120/80'),
        _text('heartRate', 'Pouls', unit: 'bpm', number: true),
      ),
      _pair(
        _text('oxygenSaturation', 'SpO₂', unit: '%', number: true),
        _text('temperature', 'Température', unit: '°C', number: true),
      ),
      _pair(
        _text('glasgowScore', 'Glasgow', unit: '/ 15', number: true),
        _text('bloodGlucose', 'Glycémie', unit: 'g/L', number: true),
      ),
      _text('painScoreEVA', 'Douleur', unit: '/ 10', number: true),
    ],
    2 => [
      _text('briefDescription', 'Synthèse de l’intervention', lines: 3),
      _text('observations', 'Observations cliniques', lines: 2),
      _text('actionsPerformed', 'Soins effectués', lines: 2),
      _text('medicationsAdministered', 'Médicaments, dose et voie', lines: 2),
      _text('destinationHospital', 'Hôpital de destination'),
      _text('receivingUnit', 'Service d’accueil'),
      _text('patientCondition', 'État à l’arrivée'),
      _text('outcome', 'Issue'),
      _text('additionalComments', 'Transmissions à l’équipe', lines: 2),
    ],
    _ => [
      _text('crewMembersSummary', 'Équipe présente', lines: 2),
      _time('departureTime', 'Départ de l’ambulance'),
      _time('arrivalPatientTime', 'Arrivée auprès du patient'),
      _time('patientPickupTime', 'Départ vers l’hôpital'),
      _time('hospitalArrivalTime', 'Arrivée à l’hôpital'),
      _time('completionTime', 'Fin de mission'),
    ],
  };

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      final loaded = ref.watch(reportProvider(widget.reportId!));
      final report = loaded.value;
      if (report == null) {
        final error = loaded.error;
        return Scaffold(
          appBar: AppBar(),
          body: error == null
              ? const LoadingView()
              : ErrorView(
                  message: failureMessage(
                    AppLocalizations.of(context),
                    error is AppFailure ? error : UnexpectedFailure(error),
                  ),
                  onRetry: () => ref.invalidate(reportProvider(widget.reportId!)),
                ),
        );
      }
      _data = {...report.data};
    }
    final last = _step == _steps.length - 1;
    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Rapport d’intervention'),
          actions: [
            TextButton(onPressed: _saving ? null : () => _save(submit: false), child: const Text('Enregistrer')),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: AppButton(
            label: last ? 'Transmettre à l’hôpital' : 'Suivant : ${_steps[_step + 1]}',
            loading: _saving,
            onPressed: () => last ? _save(submit: true) : _goTo(_step + 1),
          ),
        ),
        body: Column(
          children: [
            ContentFrame(child: SegmentBar(labels: _steps, selected: _step, onSelected: _goTo)),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.only(top: AppSpace.x5, bottom: AppSpace.x8),
                children: [
                  ContentFrame(
                    child: Column(
                      key: ValueKey(_step),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final field in _fields())
                          Padding(padding: const EdgeInsets.only(bottom: AppSpace.x4), child: field),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
