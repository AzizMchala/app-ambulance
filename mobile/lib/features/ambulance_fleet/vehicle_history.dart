import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme/app_colors.dart';
import '../../core/network/dio_provider.dart';
import '../auth/presentation/session_controller.dart';
import 'ambulance_image.dart';
import 'fleet_visuals.dart';
import 'repository.dart';
import 'service_cards.dart';
import 'vehicle_log.dart';

final _historyPattern = RegExp(
  r'^/fleet/history/[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$',
);
bool isVehicleHistory(String path) => _historyPattern.hasMatch(path);
String historyPath(String code) => '/fleet/history/$code';
String historyUrl(String code) {
  const configured = String.fromEnvironment('FLEET_WEB_URL');
  final base = configured.isNotEmpty
      ? Uri.parse(configured)
      : kIsWeb
      ? Uri.base.resolve('.')
      : Uri.parse('http://127.0.0.1:5176/');
  return base.replace(fragment: historyPath(code)).toString();
}

String? scannedPath(String? raw) {
  final uri = Uri.tryParse(raw ?? '');
  if (uri == null ||
      !['https', 'http'].contains(uri.scheme) ||
      uri.host.isEmpty ||
      !isVehicleHistory(uri.fragment)) {
    return null;
  }
  // Seule la route locale est ouverte, jamais le serveur fourni par un QR tiers.
  return uri.fragment;
}

final historyProvider = FutureProvider.autoDispose.family<Item, String>((
  ref,
  code,
) async {
  ref.watch(sessionControllerProvider);
  if (!isVehicleHistory(historyPath(code))) {
    throw StateError('Code non reconnu.');
  }
  return (await ref.watch(dioProvider).get<Item>('/api/fleet/history/$code'))
      .data!;
});

class FleetScan extends StatefulWidget {
  const FleetScan({super.key});
  @override
  State<FleetScan> createState() => _FleetScanState();
}

class _FleetScanState extends State<FleetScan> {
  bool opened = false;
  bool invalid = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scanner un véhicule')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ListView(
          padding: const EdgeInsets.all(24),
          shrinkWrap: true,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(
                aspectRatio: 1,
                child: MobileScanner(
                  errorBuilder: (_, _) => const Center(
                    child: Text(
                      'Caméra indisponible. Vérifiez les autorisations de l’application.',
                    ),
                  ),
                  onDetect: (capture) {
                    if (opened || !mounted) return;
                    final path = capture.barcodes
                        .map((b) => scannedPath(b.rawValue))
                        .whereType<String>()
                        .firstOrNull;
                    if (path == null) {
                      if (!invalid) setState(() => invalid = true);
                      return;
                    }
                    opened = true;
                    context.replace(path);
                  },
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              invalid
                  ? 'QR non reconnu. Scannez le code de la flotte.'
                  : 'Cadrez le QR code de l’ambulance pour consulter son historique.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    ),
  );
}

class VehicleQrTile extends StatelessWidget {
  const VehicleQrTile(this.code, {super.key});
  final String code;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Card(
      elevation: 0,
      color: c.actionTint,
      margin: const EdgeInsets.symmetric(vertical: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(historyPath(code)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              vehicleQr(code, 76),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Carnet du véhicule',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'QR code et historique',
                      style: TextStyle(
                        color: c.action,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: c.action),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showVehicleQr(BuildContext context, String code, String plate) =>
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(plate),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            vehicleQr(
              code,
              (MediaQuery.sizeOf(ctx).shortestSide - 128).clamp(100.0, 280.0),
            ),
            const SizedBox(height: 12),
            const Text(
              'Scannez avec l’application Urgences pour ouvrir le carnet.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: historyUrl(code)));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Copier le lien'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );

Widget vehicleQr(String code, double size) => Container(
  width: size,
  height: size,
  color: Colors.white,
  child: QrImageView(
    data: historyUrl(code),
    size: size,
    padding: EdgeInsets.all(size * .1),
    backgroundColor: Colors.white,
    semanticsLabel: 'QR code du carnet du véhicule',
  ),
);

typedef _Entry = ({
  DateTime at,
  String group,
  String title,
  String detail,
  IconData icon,
});
List<_Entry> _timeline(Item data) {
  final entries = <_Entry>[];
  void add(
    dynamic date,
    String group,
    String title,
    String detail,
    IconData icon,
  ) {
    final at = DateTime.tryParse(date?.toString() ?? '')?.toLocal();
    if (at != null) {
      entries.add((
        at: at,
        group: group,
        title: title,
        detail: detail,
        icon: icon,
      ));
    }
  }

  add(
    data['created_at'],
    'Véhicule',
    'Entrée dans la flotte',
    '',
    Icons.local_shipping_outlined,
  );
  for (final e in data.rows('events')) {
    final kind = e['category'];
    final (group, title, icon) = switch (kind) {
      'crew' => ('Équipe', 'Affectation modifiée', Icons.groups_outlined),
      'availability' => ('Entretien', 'État du véhicule', Icons.build_outlined),
      'equipment' => (
        'Équipements',
        'Inventaire modifié',
        Icons.medical_services_outlined,
      ),
      'slot' => ('Planning', 'Planning modifié', Icons.event_outlined),
      'step' => ('Missions', 'Intervention', Icons.route_outlined),
      _ => ('Véhicule', 'Fiche du véhicule', Icons.local_shipping_outlined),
    };
    add(
      e['at_time'],
      group,
      title,
      kind == 'step' ? states[e['detail']] ?? '' : e['detail'] as String,
      icon,
    );
  }
  for (final m in data.rows('missions')) {
    add(
      m['assigned_at'],
      'Missions',
      'Début de mission',
      m['completed_at'] == null ? states[m['status']] ?? '' : '',
      Icons.route_outlined,
    );
    add(
      m['completed_at'],
      'Missions',
      'Mission ${states[m['status']]?.toLowerCase() ?? 'clôturée'}',
      '',
      Icons.flag_outlined,
    );
  }
  for (final e in data.rows('logbook')) {
    final type = logTypes[e['kind']];
    if (type == null) continue;
    add(
      e['recorded_at'],
      e['odometer'] == null ? 'Entretien' : 'Relevés',
      type.$1,
      [
        if (e['odometer'] != null) "${e['odometer']} km",
        if (e['fuel_level'] != null) "${e['fuel_level']} %",
        if (e['litres'] != null) "${e['litres']} L",
        if (e['amount'] != null) "${decimalText(e['amount'] as num, 3)} TND",
        if (e['due_date'] != null)
          "Échéance le ${displayDate(e['due_date'] as String)}",
        if (e['due_km'] != null) "À ${e['due_km']} km",
      ].join(' · '),
      type.$2,
    );
  }
  for (final e in data.rows('equipment')) {
    add(
      e['created_at'],
      'Équipements',
      'Inventaire · ${e['name']}',
      "Quantité actuelle · ${e['quantity']} · ${e['operational'] == 1 ? 'Opérationnel' : 'À contrôler'}",
      Icons.medical_services_outlined,
    );
    add(
      e['checked_at'],
      'Équipements',
      'Contrôle du matériel',
      e['name'] as String,
      Icons.fact_check_outlined,
    );
  }
  for (final s in data.rows('slots')) {
    add(
      s['start_at'],
      'Planning',
      'Créneau planifié',
      "Fin · ${localTime(s['end_at'])}",
      Icons.calendar_today_outlined,
    );
  }
  return entries..sort((a, b) => b.at.compareTo(a.at));
}

class VehicleHistory extends ConsumerStatefulWidget {
  const VehicleHistory(this.code, {super.key});
  final String code;
  @override
  ConsumerState<VehicleHistory> createState() => _VehicleHistoryState();
}

class _VehicleHistoryState extends ConsumerState<VehicleHistory> {
  String filter = 'Tout';
  @override
  Widget build(BuildContext context) {
    final provider = historyProvider(widget.code);
    final async = ref.watch(provider);
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Carnet du véhicule'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: () => ref.invalidate(provider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(problem(e)),
                TextButton(
                  onPressed: () => ref.invalidate(provider),
                  child: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
        data: (v) {
          final all = _timeline(v);
          final groups = {'Tout', for (final e in all) e.group};
          final selected = groups.contains(filter) ? filter : 'Tout';
          final shown = all
              .where((e) => selected == 'Tout' || e.group == selected)
              .toList();
          final log = VehicleLog(v.rows('logbook'));
          final status = v['archived'] == 1
              ? 'Archivé'
              : v['maintenance_reason'] != null
              ? 'En maintenance'
              : v['status'] == 'AVAILABLE' && v['driver'] == null
              ? 'Départ bloqué'
              : states[v['status']] ?? '';
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
                children: [
                  FleetBanner(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v['plate_number'] as String,
                          style: const TextStyle(
                            color: Color(0xffef533b),
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        Text(
                          v['label'] as String,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          [
                            status,
                            v['governorate'],
                            bodyStyles[v['body_style']],
                            states[v['vehicle_type']],
                          ].whereType<String>().join(' · '),
                          style: const TextStyle(color: Colors.white),
                        ),
                        AmbulanceImage(
                          bodyStyle: v['body_style'] as String,
                          transparent: true,
                          height: 138,
                        ),
                        Text(
                          [
                            if (v['driver'] != null)
                              "Ambulancier · ${v['driver']}",
                            if (v['team'] != null) "Équipe · ${v['team']}",
                            if (v['maintenance_reason'] != null)
                              v['maintenance_reason'] as String,
                            if (log.km != null) 'Compteur · ${log.km} km',
                            if (log.level != null) 'Carburant · ${log.level} %',
                          ].join('\n'),
                          style: const TextStyle(
                            color: Colors.white,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Card(
                    color: c.surface,
                    elevation: 0,
                    margin: const EdgeInsets.symmetric(vertical: 14),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(12),
                      leading: const Icon(Icons.qr_code_2_rounded, size: 44),
                      title: const Text('Afficher le QR code'),
                      subtitle: const Text(
                        'Accès réservé au personnel autorisé',
                      ),
                      trailing: const Icon(Icons.fullscreen),
                      onTap: () => showVehicleQr(
                        context,
                        widget.code,
                        v['plate_number'] as String,
                      ),
                    ),
                  ),
                  Text(
                    'Historique · ${all.length}',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final group in groups)
                        ChoiceChip(
                          label: Text(group),
                          showCheckmark: false,
                          selected: group == selected,
                          onSelected: (_) => setState(() => filter = group),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final (i, e) in shown.indexed) ...[
                    if (i == 0 || !DateUtils.isSameDay(shown[i - 1].at, e.at))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          dayLabel(e.at),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: c.inkMuted,
                          ),
                        ),
                      ),
                    FleetReveal(
                      key: ValueKey((selected, i)),
                      Card(
                        color: c.surface,
                        elevation: 0,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: c.actionTint,
                            child: Icon(e.icon, color: c.action, size: 20),
                          ),
                          title: Text(
                            e.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            [
                              hourLabel(e.at),
                              if (e.detail.isNotEmpty) e.detail,
                            ].join(' · '),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
