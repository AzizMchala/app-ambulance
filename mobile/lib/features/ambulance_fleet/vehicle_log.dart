import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'repository.dart';
import 'fleet_visuals.dart';
import 'service_cards.dart';

const logTypes = {
  'reading': ('Kilométrage', Icons.speed_rounded),
  'fuel': ('Carburant', Icons.local_gas_station_outlined),
  'oil': ('Vidange', Icons.oil_barrel_outlined),
  'service': ('Révision', Icons.build_outlined),
};
const maintenanceTypes = ['oil', 'service'];
const logSections = {
  'fuel': 'Carburant',
  'reading': 'Kilométrage',
  'maintenance': 'Maintenance préventive',
};
String decimalText(num value, int digits) =>
    value.toStringAsFixed(digits).replaceAll('.', ',');
String displayDate(String value) => value.split('-').reversed.join('/');

class VehicleLog {
  VehicleLog(this.rows, {DateTime? today}) : now = today ?? DateTime.now();
  factory VehicleLog.from(Item data, Item v) => VehicleLog(
    data['logbook'] == null
        ? <Item>[]
        : data
              .rows('logbook')
              .where((r) => r['ambulance_id'] == v['id'])
              .toList(),
  );
  // Le serveur renvoie les écritures par ordre décroissant.
  final List<Item> rows;
  final DateTime now;
  late final byKind = <String, Item>{
    for (final r in rows.reversed) r['kind'] as String: r,
  };
  Item? latest(String kind) => byKind[kind];
  late final List<Item> readings = rows
      .where((r) => r['odometer'] != null)
      .toList();
  int? get km => readings.firstOrNull?['odometer'] as int?;
  int? get level =>
      rows.where((r) => r['fuel_level'] != null).firstOrNull?['fuel_level']
          as int?;
  int get distance =>
      readings.isEmpty ? 0 : km! - (readings.last['odometer'] as int);
  late final List<Item> fills = rows.where((r) => r['kind'] == 'fuel').toList();
  double total(String field) =>
      fills.fold<int>(0, (n, r) => n + ((r[field] as num) * 1000).round()) /
      1000;
  double? get consumption {
    final entries = fills;
    final newest = entries.indexWhere((r) => r['fuel_level'] == 100);
    final oldest = entries.lastIndexWhere((r) => r['fuel_level'] == 100);
    if (newest < 0 || newest == oldest) return null;
    final span =
        (entries[newest]['odometer'] as int) -
        (entries[oldest]['odometer'] as int);
    if (span <= 0) return null;
    final used = entries
        .sublist(newest, oldest)
        .fold<double>(0, (n, r) => n + (r['litres'] as num));
    return used * 100 / span;
  }

  List<String> alerts(String kind) {
    final row = latest(kind);
    if (row == null) return [];
    final result = <String>[];
    if (row['due_date'] != null) {
      final days = DateTime.parse(
        "${row['due_date']}T00:00:00Z",
      ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
      if (days <= 30) {
        result.add(
          days < 0
              ? 'Échéance dépassée'
              : days == 0
              ? 'Aujourd’hui'
              : 'Dans $days j',
        );
      }
    }
    final due = row['due_km'] as int?;
    final current = km;
    if (due != null && current != null && due - current <= 500) {
      result.add(
        due <= current ? 'Kilométrage atteint' : 'Encore ${due - current} km',
      );
    }
    return result;
  }

  List<String> get reminders => [
    for (final k in maintenanceTypes)
      if (alerts(k).isNotEmpty) k,
  ];
  String summary(String section) {
    if (section == 'fuel') {
      return [
        level == null ? 'Niveau non relevé' : '$level %',
        if (fills.isNotEmpty) '${decimalText(total('amount'), 3)} TND',
      ].join(' · ');
    }
    if (section == 'reading') {
      return km == null ? 'Ajouter un relevé' : '$km km · +$distance km';
    }
    const keys = maintenanceTypes;
    final due = keys.where((k) => alerts(k).isNotEmpty);
    if (due.isNotEmpty) {
      return due
          .map((k) => '${logTypes[k]!.$1} · ${alerts(k).first}')
          .join('\n');
    }
    return '${keys.where((k) => latest(k) != null).length} / 2 échéances renseignées';
  }
}

class LogPage extends StatelessWidget {
  const LogPage({
    super.key,
    required this.log,
    required this.section,
    required this.vehicle,
    required this.admin,
    required this.writable,
    required this.submit,
  });
  final VehicleLog log;
  final Item vehicle;
  final String section;
  final bool admin, writable;
  final void Function(String, Item, String?) submit;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fuel = section == 'fuel', reading = section == 'reading';
    const deadlines = maintenanceTypes;
    final entries = fuel
        ? log.fills
        : reading
        ? log.readings
        : log.rows.where((e) => deadlines.contains(e['kind'])).toList();
    void add(String kind) {
      submit(
        fuel
            ? 'Ajouter un ravitaillement'
            : reading
            ? 'Relever le compteur'
            : logTypes[kind]!.$1,
        {
          'kind': kind,
          if (reading || fuel) ...{'odometer': log.km, 'fuelLevel': null},
          if (fuel) ...{'litres': null, 'amount': null},
          if (!reading && !fuel) 'dueDate': null,
          if (!reading && !fuel) 'dueKm': null,
        },
        null,
      );
    }

    String details(Item e) => [
      if (e['odometer'] != null) "${e['odometer']} km",
      if (e['fuel_level'] != null) "${e['fuel_level']} %",
      if (e['litres'] != null) "${e['litres']} L",
      if (e['amount'] != null) "${decimalText(e['amount'] as num, 3)} TND",
      if (e['due_date'] != null) displayDate(e['due_date'] as String),
      if (e['due_km'] != null) "${e['due_km']} km",
    ].join(' · ');
    Widget metric(String name, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FleetBanner(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "${vehicle['label']} · ${vehicle['plate_number']}",
                style: const TextStyle(
                  color: Color(0xffffc7b8),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 24,
                runSpacing: 10,
                children: [
                  if (fuel) ...[
                    metric(
                      'Réservoir',
                      log.level == null ? '—' : '${log.level} %',
                    ),
                    metric(
                      'Volume cumulé',
                      '${decimalText(log.total('litres'), 3)} L',
                    ),
                    metric(
                      'Dépenses',
                      '${decimalText(log.total('amount'), 3)} TND',
                    ),
                    metric(
                      'Consommation moyenne',
                      log.consumption == null
                          ? '—'
                          : '${decimalText(log.consumption!, 2)} L/100 km',
                    ),
                  ] else if (reading) ...[
                    metric('Compteur', log.km == null ? '—' : '${log.km} km'),
                    metric('Depuis le premier relevé', '${log.distance} km'),
                  ] else ...[
                    metric(
                      'Échéances suivies',
                      '${deadlines.where((k) => log.latest(k) != null).length} / 2',
                    ),
                    metric(
                      'Alertes',
                      '${deadlines.where((k) => log.alerts(k).isNotEmpty).length}',
                    ),
                  ],
                ],
              ),
              if (fuel && log.level != null) ...[
                const SizedBox(height: 15),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: log.level! / 100),
                  duration: motion(context, 700),
                  builder: (_, value, _) => LinearProgressIndicator(
                    value: value,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(8),
                    color: const Color(0xff91efd2),
                    backgroundColor: Colors.white24,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (fuel)
          const Text(
            'La moyenne utilise les ravitaillements entre deux pleins à 100 % à des kilométrages différents.',
          ),
        if (fuel || reading) ...[
          if (writable)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FilledButton.icon(
                onPressed: () => add(section),
                icon: const Icon(Icons.add),
                label: Text(
                  fuel ? 'Ajouter un ravitaillement' : 'Relever le compteur',
                ),
              ),
            ),
        ] else ...[
          const Text('Alerte à 30 jours ou 500 km de l’échéance.'),
          if (section == 'maintenance' && log.km == null)
            const Text(
              'Ajoutez un relevé pour activer les alertes kilométriques.',
            ),
          for (final k in deadlines)
            FleetReveal(
              Card(
                margin: const EdgeInsets.only(top: 12),
                color: c.surface,
                elevation: 0,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(logTypes[k]!.$2, color: c.action),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              logTypes[k]!.$1,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        log.latest(k) == null
                            ? 'À renseigner'
                            : details(log.latest(k)!),
                      ),
                      if (log.alerts(k).isNotEmpty)
                        Text(
                          log.alerts(k).join(' · '),
                          style: TextStyle(
                            color: c.danger,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      if (admin)
                        TextButton.icon(
                          onPressed: () => add(k),
                          icon: const Icon(Icons.event_outlined),
                          label: Text(
                            log.latest(k) == null
                                ? 'Définir l’échéance'
                                : 'Nouvelle échéance',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        const SizedBox(height: 22),
        Text('Historique', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (entries.isEmpty) const Text('Aucune saisie pour ce véhicule.'),
        for (final e in entries)
          Card(
            color: c.surface,
            elevation: 0,
            child: ListTile(
              title: Text(details(e)),
              subtitle: Text(
                "${logTypes[e['kind']]!.$1} · ${localTime(e['recorded_at'])}",
              ),
              trailing:
                  admin &&
                      (reading || fuel
                          ? e == log.readings.firstOrNull
                          : e == log.latest(e['kind'] as String))
                  ? IconButton(
                      tooltip: 'Annuler la dernière saisie',
                      icon: Icon(Icons.undo, color: c.danger),
                      onPressed: () => submit(
                        'Annuler cette saisie ?',
                        {'kind': e['kind'], 'undoId': e['id']},
                        'La saisie sera supprimée et les indicateurs recalculés.',
                      ),
                    )
                  : null,
            ),
          ),
      ],
    );
  }
}
