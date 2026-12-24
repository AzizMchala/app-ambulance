import 'vehicle_history.dart';
import 'vehicle_log.dart';
import 'missions_board.dart';
import 'coverage.dart' show ready;
import 'fleet_help.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../auth/presentation/account_menu.dart';
import 'repository.dart';
import 'editor.dart';
import 'compass.dart';
import 'dashboard.dart';
import 'fleet_statistics.dart';
import 'fleet_visuals.dart';
import 'service_cards.dart';
import '../../app/theme/app_colors.dart';
import 'regions.dart';

final fleetRoutes = [
  GoRoute(
    path: '/fleet/history/:code',
    builder: (_, s) => VehicleHistory(s.pathParameters['code']!),
  ),
  GoRoute(path: '/fleet/scan', builder: (_, s) => const FleetScan()),
  GoRoute(path: '/fleet/compass', builder: (_, s) => const CompassScreen()),
  GoRoute(
    path: '/fleet/:page',
    builder: (_, s) => FleetScreen(
      s.pathParameters['page']!,
      int.tryParse(s.uri.queryParameters['id'] ?? ''),
    ),
  ),
];

class FleetScreen extends ConsumerStatefulWidget {
  const FleetScreen(this.page, this.id, {super.key});
  final String page;
  final int? id;
  @override
  ConsumerState<FleetScreen> createState() => _FleetState();
}

class _FleetState extends ConsumerState<FleetScreen> {
  String filter = '', query = '';
  final foldedTeams = <int>{};
  Timer? timer;
  static const titles = {
    ...logSections,
    'home': 'Mon service',
    'list': 'Flotte',
    'statistics': 'Statistiques',
    'vehicle': 'Ambulance',
    'profiles': 'Équipe',
    'equipment': 'Équipements',
    'slots': 'Planning',
    'missions': 'Missions',
    'mission': 'Suivi de mission',
    'availability': 'Disponibilité',
  };
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          !ref.read(fleetData).isLoading) {
        ref.invalidate(fleetData);
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void open(String page, [dynamic id]) =>
      context.push('/fleet/$page${id == null ? '' : '?id=$id'}');
  Future<void> edit(
    String title,
    String action,
    Item body, {
    Map<String, Map<Object, String>> choices = const {},
    String? warning,
    String? after,
    bool back = false,
  }) async {
    final id = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          FleetEditor(title, action, body, choices: choices, warning: warning),
    );
    if (id == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Modification enregistrée'),
        duration: Duration(seconds: 2),
      ),
    );
    if (after != null) open(after, id);
    if (back && context.canPop()) context.pop();
  }

  Item keyOf(Item? r) => {
    if (r != null) ...{'id': r['id'], 'version': r['version']},
  };
  Widget action(String title, IconData icon, VoidCallback tap) =>
      OutlinedButton.icon(
        onPressed: tap,
        icon: Icon(icon, size: 18),
        label: Text(title),
      );
  Widget group(List<Widget> items) =>
      Wrap(spacing: 8, runSpacing: 4, children: items);
  Widget tile(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback? tap, {
    Widget? trailing,
    bool offline = false,
  }) => Card(
    elevation: 0,
    color: offline ? context.colors.dangerTint : context.colors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: context.colors.line),
    ),
    margin: const EdgeInsets.symmetric(vertical: 5),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: offline ? context.colors.surface : context.colors.actionTint,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Icon(
          icon,
          size: 21,
          color: offline ? context.colors.danger : context.colors.action,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          color: context.colors.ink,
        ),
      ),
      subtitle: Text(subtitle),
      onTap: tap,
      trailing:
          trailing ?? (tap == null ? null : const Icon(Icons.chevron_right)),
    ),
  );
  Map<String, Map<Object, String>> crewOptions(Item data, [int? id]) {
    final others = data.rows('vehicles').where((v) => v['id'] != id);
    return {
      'teamId': {
        -1: 'Sans équipe',
        for (final t in data.rows('teams'))
          if (!others.any((v) => v['team_id'] == t['id']))
            t['id'] as int: "${t['name']} · ${t.rows('members').length} pers.",
      },
      'userId': {
        for (final p in data.rows('profiles'))
          if (p['approved'] == 1 &&
              !others.any((v) => v['paramedic_user_id'] == p['user_id']))
            p['user_id'] as int: p['full_name'] as String,
      },
    };
  }

  void vehicleForm([Item? v]) => edit(
    v == null ? 'Ajouter une ambulance' : 'Modifier le véhicule',
    'vehicle',
    {
      ...keyOf(v),
      'bodyStyle': v?['body_style'] ?? 'VAN',
      'label': v?['label'],
      'registration': v?['plate_number'],
      if (ref.read(fleetData).value?['admin'] == true &&
          v?['status'] != 'ASSIGNED')
        'governorate': v?['governorate'],
      'vehicleType': v?['vehicle_type'] ?? 'BASIC',
      if (v == null) ...{'teamId': -1, 'userId': null},
    },
    choices: {
      if (v == null) ...crewOptions(ref.read(fleetData).requireValue),
      'governorate': {for (final name in governorates) name: name},
      'vehicleType': {
        for (final k in ['BASIC', 'MEDICALIZED', 'INTENSIVE_CARE'])
          k: states[k]!,
      },
    },
    after: v == null ? 'vehicle' : null,
  );

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(fleetData);
    final car = widget.page == 'vehicle'
        ? async.value
              ?.rows('vehicles')
              .where((v) => v['id'] == widget.id)
              .firstOrNull
        : null;
    return Scaffold(
      floatingActionButton: const FleetHelp(),
      appBar: AppBar(
        title: Text(titles[widget.page] ?? 'Flotte'),
        actions: [
          if (car != null && car['qr_key'] is String)
            TextButton.icon(
              onPressed: () => showVehicleQr(
                context,
                car['qr_key'] as String,
                car['plate_number'] as String,
              ),
              icon: const Icon(Icons.qr_code_2),
              label: const Text('QR code'),
            ),
          if (widget.page == 'list' || widget.page == 'home')
            IconButton(
              tooltip: 'Scanner un véhicule',
              onPressed: () => context.push('/fleet/scan'),
              icon: const Icon(Icons.qr_code_scanner),
            ),
          IconButton(
            tooltip: 'Actualiser',
            onPressed: async.isLoading ? null : () => ref.invalidate(fleetData),
            icon: const Icon(Icons.refresh),
          ),
          const AccountMenuButton(),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: widget.page == 'list' ? 1140 : 760,
          ),
          child: async.when(
            skipLoadingOnRefresh: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(problem(e)),
                  action(
                    'Réessayer',
                    Icons.refresh,
                    () => ref.invalidate(fleetData),
                  ),
                ],
              ),
            ),
            data: (data) => AbsorbPointer(
              // Keep team navigation available during background refreshes.
              absorbing: async.isLoading && widget.page != 'profiles',
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 78),
                children: [
                  SizedBox(
                    height: 2,
                    child: async.isLoading
                        ? const LinearProgressIndicator()
                        : null,
                  ),
                  if (!logSections.containsKey(widget.page) &&
                      ![
                        'list',
                        'statistics',
                        'vehicle',
                        'slots',
                        'availability',
                        'equipment',
                        'profiles',
                        'missions',
                        'mission',
                      ].contains(widget.page)) ...[
                    Text(
                      'HÔPITAL X',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 10),
                  ],
                  ...content(data),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget revealMembers(Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 310),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.topCenter,
      child: child,
    );
  }

  List<Widget> content(Item data) {
    final admin = data['admin'] == true;
    final dispatch = data['dispatcher'] == true;
    final vehicles = data.rows('vehicles'),
        profiles = data.rows('profiles'),
        missions = data.rows('missions');
    final teams = data.rows('teams');
    Item? crew(Item v) =>
        teams.where((t) => t['id'] == v['team_id']).firstOrNull;
    String roster(Item t) => t
        .rows('members')
        .map((m) => "${m['name']} · ${m['specialty']}")
        .join('\n');
    final requests = data.rows('requests');
    final page = widget.page;
    final id = widget.id;
    final writable = admin || !dispatch;
    final items = <Widget>[];
    const missing = Text('Élément indisponible ou accès refusé.');
    String label(Item x) => states[x['status']] ?? '';
    Item? agent(Item x) => profiles
        .where((p) => p['user_id'] == x['paramedic_user_id'])
        .firstOrNull;
    Item? active(Item x) => missions
        .where((m) => m['ambulance_id'] == x['id'] && m['active_flag'] != null)
        .firstOrNull;
    Widget vehicleTile(Item x) => tile(
      '${x['label']}  ·  ${x['plate_number']}',
      agent(x) == null
          ? (x['status'] == 'AVAILABLE' ? 'Départ bloqué' : label(x))
          : '${label(x)}  •  ${agent(x)!['full_name']}',
      Icons.airport_shuttle_outlined,
      () => open('vehicle', x['id']),
    );
    Widget missionTile(Item m) => tile(
      'SOS  ·  ${label(m)}',
      'Mission  •  ${localTime(m['assigned_at'])}',
      Icons.route_outlined,
      () => open('mission', m['id']),
    );
    void profileForm(Item p) => edit('Modifier le profil', 'profile', {
      ...keyOf(p),
      if (admin && p['local_driver'] == 1) 'name': p['full_name'],
      'professionalId': p['professional_id'],
      'qualification': p['qualification'],
    });

    if (page == 'statistics') {
      return [
        if (dispatch)
          FleetStatistics(data: data, now: DateTime.now())
        else
          missing,
      ];
    }
    if (page == 'list' && dispatch) {
      return [
        FleetDashboard(
          data: data,
          open: open,
          add: () => vehicleForm(),
          requests: () => context.go('/hospital'),
        ),
      ];
    }
    if (page == 'home' || page == 'list') {
      final available = vehicles
          .where((v) => v['status'] == 'AVAILABLE')
          .length;
      items.add(
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xff103e43),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dispatch ? 'Parc ambulancier' : 'Mon ambulance',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                '$available disponible(s)   •   ${missions.where((m) => m['active_flag'] != null).length} en mission',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
      );
      items.add(const SizedBox(height: 12));
      items.add(
        group([
          if (admin)
            FilledButton.icon(
              onPressed: () => vehicleForm(),
              icon: const Icon(Icons.add),
              label: const Text('Ambulance'),
            ),
          action(
            dispatch ? 'Équipe' : 'Mon profil',
            Icons.badge_outlined,
            () => open('profiles'),
          ),
          action('Missions', Icons.route, () => open('missions')),
          if (dispatch)
            action(
              'Demandes',
              Icons.emergency_outlined,
              () => context.go('/hospital'),
            ),
          if (!dispatch)
            action('Boussole', Icons.explore_outlined, () => open('compass')),
          if (page == 'home') action('Flotte', Icons.list, () => open('list')),
        ]),
      );
      if (page == 'home') {
        for (final v in vehicles) {
          items.add(vehicleTile(v));
          if (active(v) != null) items.add(missionTile(active(v)!));
          items.add(
            action(
              'Planning',
              Icons.calendar_month,
              () => open('slots', v['id']),
            ),
          );
        }
        if (vehicles.isEmpty) items.add(const Text('Aucun véhicule affecté.'));
        return items;
      }
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Nom ou immatriculation',
            ),
            onChanged: (s) => setState(() => query = s.trim().toLowerCase()),
          ),
        ),
      );
      items.add(
        group([
          for (final k in [
            '',
            'AVAILABLE',
            'ASSIGNED',
            'MAINTENANCE',
            'OUT_OF_SERVICE',
          ])
            ChoiceChip(
              label: Text(states[k] ?? 'Toutes'),
              selected: filter == k,
              onSelected: (_) => setState(() => filter = k),
            ),
        ]),
      );
      final shown = vehicles.where(
        (v) =>
            (filter.isEmpty || filter == v['status']) &&
            '${v['label']} ${v['plate_number']}'.toLowerCase().contains(query),
      );
      items.addAll(shown.map(vehicleTile));
      if (shown.isEmpty) {
        items.add(const Text('Aucun véhicule pour cette sélection.'));
      }
      return items;
    }
    if (page == 'profiles') {
      final c = context.colors;
      String status(Item p) => p['approved'] == 1
          ? 'Approuvé'
          : p['rejection_reason'] == null
          ? 'En attente'
          : 'Refusé';
      void teamForm([Item? team]) => edit(
        team == null ? 'Créer une équipe' : 'Modifier l’équipe',
        'team',
        {
          ...keyOf(team),
          'name': team?['name'] ?? '',
          'members': <Item>[
            if (team == null)
              {'name': '', 'specialty': 'Infirmier'}
            else
              for (final m in team.rows('members'))
                {'name': m['name'], 'specialty': m['specialty']},
          ],
        },
      );
      final free = teams
          .where((t) => !vehicles.any((v) => v['team_id'] == t['id']))
          .length;
      final assignments = {
        for (final v in vehicles)
          if (v['paramedic_user_id'] != null) v['paramedic_user_id']: v,
      };
      items.add(
        FleetBanner(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              hospitalLabel(),
              const SizedBox(height: 10),
              const Text(
                'Équipes médicales',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  fontSize: 23,
                ),
              ),
              const SizedBox(height: 6),
              AnimatedSwitcher(
                duration: motion(context, 320),
                child: Text(
                  'Équipes libres · $free / ${teams.length}',
                  key: ValueKey((free, teams.length)),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              const SizedBox(height: 12),
              TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: teams.isEmpty ? 0 : free / teams.length,
                ),
                duration: motion(context, 750),
                curve: Curves.easeOutCubic,
                builder: (_, value, _) => LinearProgressIndicator(
                  value: value,
                  color: const Color(0xff88ead1),
                  backgroundColor: Colors.white24,
                  borderRadius: BorderRadius.circular(8),
                  minHeight: 6,
                ),
              ),
              if (admin) ...[
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => teamForm(),
                  icon: const Icon(Icons.group_add_outlined),
                  label: const Text('Créer une équipe'),
                ),
              ],
            ],
          ),
        ),
      );
      if (teams.isEmpty) {
        items.add(
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Aucune équipe médicale. Regroupez vos soignants par nom et fonction.',
            ),
          ),
        );
      }
      for (final t in teams) {
        final car = vehicles.where((v) => v['team_id'] == t['id']).firstOrNull;
        final busy = car?['status'] == 'ASSIGNED';
        final teamId = t['id'] as int;
        final expanded = !foldedTeams.contains(teamId);
        final members = t.rows('members');
        final count = members.length;
        final color = car == null
            ? c.success
            : Theme.of(context).colorScheme.primary;
        items.add(
          FleetReveal(
            key: ValueKey(('team', t['id'], t['version'])),
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(color.withValues(alpha: .09), c.surface),
                    c.surface,
                  ],
                  stops: const [0, .68],
                ),
                boxShadow: [
                  BoxShadow(
                    color: c.shadow.withValues(alpha: .05),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color.withValues(alpha: .3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: color,
                        child: Icon(Icons.groups_rounded, color: c.surface),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t['name'] as String,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18,
                                  ),
                            ),
                            Text(
                              car == null
                                  ? 'Libre'
                                  : "${busy ? 'En mission' : 'Affectée'} · ${car['label']}",
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (admin && !busy)
                        IconButton(
                          tooltip: 'Modifier l’équipe',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => teamForm(t),
                        ),
                      if (admin && !busy)
                        IconButton(
                          tooltip: 'Supprimer l’équipe',
                          icon: Icon(Icons.delete_outline, color: c.danger),
                          onPressed: () => edit(
                            'Supprimer ${t['name']} ?',
                            'deleteTeam',
                            {
                              ...keyOf(t),
                              if (car != null) 'ambulanceId': car['id'],
                            },
                            warning: car == null
                                ? 'La liste des membres de cette équipe sera supprimée.'
                                : "L’équipe sera détachée de ${car['label']} et sa liste de membres sera supprimée. Le véhicule et son ambulancier seront conservés.",
                          ),
                        ),
                    ],
                  ),
                  if (admin && busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Suppression possible après la clôture de la mission.',
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: c.inkSoft,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed: () => setState(() {
                      if (expanded) {
                        foldedTeams.add(teamId);
                      } else {
                        foldedTeams.remove(teamId);
                      }
                    }),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            count == 1 ? '1 membre' : '$count membres',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        AnimatedRotation(
                          turns: expanded ? 0.5 : 0,
                          duration: motion(context, 240),
                          child: const Icon(Icons.expand_more_rounded),
                        ),
                      ],
                    ),
                  ),
                  revealMembers(
                    expanded
                        ? LayoutBuilder(
                            builder: (context, box) {
                              final cols = box.maxWidth >= 760
                                  ? 3
                                  : box.maxWidth >= 500
                                  ? 2
                                  : 1;
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final m in members)
                                    SizedBox(
                                      width:
                                          (box.maxWidth - 8 * (cols - 1)) /
                                          cols,
                                      child: FleetReveal(
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: c.actionTint.withValues(
                                              alpha: .55,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                Icons.medical_services_outlined,
                                                size: 20,
                                                color: c.action,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text.rich(
                                                  TextSpan(
                                                    children: [
                                                      TextSpan(
                                                        text:
                                                            m['name'] as String,
                                                        style: TextStyle(
                                                          color: c.ink,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                      TextSpan(
                                                        text:
                                                            " · ${m['specialty']}",
                                                        style: TextStyle(
                                                          color: c.inkSoft,
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            children: [
              Icon(Icons.badge_outlined, color: c.action),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Ambulanciers',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              AnimatedSwitcher(
                duration: motion(context, 280),
                child: CircleAvatar(
                  key: ValueKey(profiles.length),
                  radius: 16,
                  backgroundColor: c.actionTint,
                  child: Text(
                    '${profiles.length}',
                    style: TextStyle(
                      color: c.action,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      String availability(Item p) {
        final car = assignments[p['user_id']];
        if (p['approved'] != 1) return 'Indisponible';
        if (car == null) return 'Disponible';
        return car['status'] == 'ASSIGNED' ? 'En mission' : 'Affecté';
      }

      if (admin) {
        items.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Ajouter un ambulancier'),
                onPressed: () =>
                    edit('Ajouter un ambulancier', 'createDriver', {
                      'name': '',
                      'professionalId': '',
                      'qualification': null,
                      'approved': true,
                    }),
              ),
            ),
          ),
        );
      }
      if (profiles.isEmpty) {
        items.add(
          FleetReveal(
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: c.line),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: c.actionTint,
                    child: Icon(Icons.person_add_alt_1, color: c.action),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Aucun ambulancier',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Les conducteurs ajoutés et leur disponibilité apparaîtront ici.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.inkMuted),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.tonalIcon(
                    onPressed: () => open('list'),
                    icon: const Icon(Icons.airport_shuttle_outlined),
                    label: const Text('Voir la flotte'),
                  ),
                ],
              ),
            ),
          ),
        );
        return items;
      }
      items.add(
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Nom, identifiant ou véhicule',
            isDense: true,
          ),
          onChanged: (s) => setState(() => query = s.trim().toLowerCase()),
        ),
      );
      items.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Wrap(
            spacing: 6,
            children: [
              for (final k in [
                '',
                'Disponible',
                'Affecté',
                'En mission',
                'En attente',
                'Refusé',
              ])
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(k.isEmpty ? 'Tous' : k),
                  selected: filter == k,
                  onSelected: (_) => setState(() => filter = k),
                ),
            ],
          ),
        ),
      );
      final visible = profiles.where(
        (p) =>
            (filter.isEmpty ||
                filter == status(p) ||
                filter == availability(p)) &&
            "${p['full_name']} ${p['professional_id']} ${assignments[p['user_id']]?['label'] ?? ''}"
                .toLowerCase()
                .contains(query),
      );
      if (visible.isEmpty) {
        items.add(const Text('Aucun profil pour cette sélection.'));
      }
      for (final p in visible) {
        final assigned = assignments[p['user_id']];
        final busy = assigned?['status'] == 'ASSIGNED';
        final availabilityColor = p['approved'] != 1
            ? c.inkMuted
            : assigned == null
            ? c.success
            : busy
            ? c.action
            : c.warning;
        final approved = p['approved'] == 1;
        final rejected = !approved && p['rejection_reason'] != null;
        final tone = approved
            ? c.success
            : rejected
            ? c.danger
            : c.warning;
        final name = p['full_name'].toString();
        final impact = assigned == null
            ? ''
            : " Le véhicule ${assigned['label']} devra recevoir un nouvel ambulancier.";
        items.add(
          FleetReveal(
            key: ValueKey((p['id'], p['version'], filter)),
            AnimatedContainer(
              duration: motion(context, 300),
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(tone.withValues(alpha: .07), c.surface),
                    c.surface,
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: tone.withValues(alpha: .28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 23,
                        backgroundColor: tone.withValues(alpha: .12),
                        child: Text(
                          name
                              .trim()
                              .split(RegExp(r'\s+'))
                              .take(2)
                              .map((w) => w.characters.take(1).toString())
                              .join()
                              .toUpperCase(),
                          style: TextStyle(
                            color: tone,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                color: c.ink,
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (writable)
                        IconButton(
                          tooltip: 'Modifier',
                          onPressed: () => profileForm(p),
                          icon: Icon(
                            Icons.edit_outlined,
                            color: c.action,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: tone.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              approved
                                  ? Icons.verified_outlined
                                  : rejected
                                  ? Icons.block
                                  : Icons.schedule,
                              size: 16,
                              color: tone,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              status(p),
                              style: TextStyle(
                                color: tone,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        p['qualification'] == null
                            ? 'Grade non renseigné'
                            : "Grade · ${p['qualification']}",
                        style: TextStyle(color: c.inkMuted, fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedContainer(
                    duration: motion(context, 300),
                    decoration: BoxDecoration(
                      color: availabilityColor.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          assigned == null
                              ? Icons.person_outline
                              : Icons.airport_shuttle_outlined,
                          size: 20,
                          color: availabilityColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            assigned == null
                                ? availability(p)
                                : "${availability(p)} · ${assigned['label']}",
                            style: TextStyle(
                              color: availabilityColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (rejected)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        "Motif du refus · ${p['rejection_reason']}",
                        style: TextStyle(color: c.danger),
                      ),
                    ),
                  if (admin) ...[
                    Divider(height: 24, color: c.line),
                    if (busy)
                      const Text(
                        'En mission · Refus, archivage et suppression disponibles après la clôture.',
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (!approved)
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.check, size: 17),
                              label: const Text('Approuver'),
                              onPressed: () => edit(
                                'Approuver $name ?',
                                'approve',
                                {...keyOf(p), 'approved': true},
                                warning:
                                    'Cet agent pourra être affecté à une ambulance.',
                              ),
                            ),
                          if (!rejected)
                            OutlinedButton.icon(
                              icon: const Icon(Icons.block, size: 17),
                              label: const Text('Refuser'),
                              onPressed: () => edit(
                                'Refuser $name ?',
                                'approve',
                                {
                                  ...keyOf(p),
                                  'approved': false,
                                  'reason': null,
                                },
                                warning:
                                    'Le profil restera visible dans les refusés.$impact',
                              ),
                            ),
                          if (approved && assigned == null)
                            action(
                              'Affecter',
                              Icons.airport_shuttle,
                              () => open('list'),
                            ),
                          TextButton.icon(
                            icon: const Icon(Icons.archive_outlined, size: 17),
                            label: const Text('Archiver'),
                            onPressed: () => edit(
                              'Archiver $name ?',
                              'archiveProfile',
                              keyOf(p),
                              warning:
                                  'Le profil sera conservé et retiré de la liste.$impact',
                            ),
                          ),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: c.danger,
                            ),
                            icon: const Icon(Icons.delete_outline, size: 18),
                            label: const Text('Supprimer'),
                            onPressed: () => edit(
                              'Supprimer $name ?',
                              'deleteProfile',
                              keyOf(p),
                              warning:
                                  'Le profil sera définitivement supprimé. Le compte et l’historique des missions seront conservés.$impact',
                            ),
                          ),
                        ],
                      ),
                  ],
                ],
              ),
            ),
          ),
        );
      }
      return items;
    }
    if (page == 'missions') {
      final available = vehicles.where(ready).toList();
      return [
        MissionsBoard(
          data: data,
          available: available.length,
          onMission: (m) => open('mission', m['id']),
          onRequest: (r) async {
            if (available.isEmpty) {
              open('list');
              return;
            }
            final car = await showDialog<Item>(
              context: context,
              builder: (ctx) => SimpleDialog(
                title: Text(
                  "Choisir une ambulance · ${r['address'] ?? 'Position GPS'}",
                ),
                children: [
                  for (final v in available)
                    ListTile(
                      leading: const Icon(Icons.airport_shuttle_outlined),
                      title: Text("${v['label']} · ${v['plate_number']}"),
                      subtitle: Text(
                        [
                          v['governorate'],
                          agent(v)?['full_name'],
                          crew(v)?['name'],
                        ].whereType<String>().join(' · '),
                      ),
                      onTap: () => Navigator.pop(ctx, v),
                    ),
                ],
              ),
            );
            if (car == null || !mounted) return;
            await edit(
              "Affecter ${car['label']} à ce SOS ?",
              'reserve',
              {...keyOf(car), 'sosId': r['id']},
              warning:
                  r['address']?.toString() ??
                  'Confirmez le départ de cette ambulance.',
              after: 'mission',
            );
          },
        ),
      ];
    }
    if (page == 'mission') {
      final m = missions.where((x) => x['id'] == id).firstOrNull;
      if (m == null) return [missing];
      final vehicle = vehicles
          .where((v) => v['id'] == m['ambulance_id'])
          .firstOrNull;
      const steps = [
        'ASSIGNED',
        'EN_ROUTE',
        'ON_SITE',
        'TRANSPORTING',
        'ARRIVED',
        'COMPLETED',
      ];
      final index = steps.indexOf(m['status'] as String);
      return [
        FleetBanner(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'SUIVI DE MISSION',
                style: const TextStyle(
                  color: Color(0xff96f3da),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'SOS · ${label(m)}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Affectée le ${missionTime(m['assigned_at'])}",
                style: const TextStyle(color: Colors.white),
              ),
              if (m['completed_at'] != null)
                Text(
                  "${label(m)} le ${missionTime(m['completed_at'])}",
                  style: const TextStyle(color: Colors.white),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (vehicle != null && m['active_flag'] != null)
          vehicleTile(vehicle)
        else if (m['plate_number'] != null)
          tile(
            m['vehicle_label']?.toString() ?? 'Ambulance',
            m['plate_number'].toString(),
            Icons.airport_shuttle_outlined,
            null,
          ),
        if (vehicle != null && m['active_flag'] != null)
          if (crew(vehicle) case final Item t)
            tile(
              'Équipe · ${t['name']}',
              roster(t),
              Icons.groups_outlined,
              null,
            ),
        if (m['address'] != null) Text(m['address'] as String),
        if (m['latitude'] != null) Text('${m['latitude']}, ${m['longitude']}'),
        if (dispatch)
          action(
            'Détails du SOS',
            Icons.open_in_new,
            () => context.push('/hospital/${m['sos_request_id']}'),
          ),
        if (index >= 0)
          for (final (i, s) in steps.indexed)
            ListTile(
              leading: Icon(
                i <= index ? Icons.check_circle : Icons.circle_outlined,
                color: i <= index ? Colors.teal : null,
              ),
              title: Text(states[s]!),
            ),
        if (m['active_flag'] != null &&
            index >= 0 &&
            index < steps.length - 1) ...[
          FilledButton(
            onPressed: () => edit(
              'Passer à « ${states[steps[index + 1]]} » ?',
              'advance',
              {...keyOf(m), 'status': steps[index + 1]},
              warning: 'Cette étape sera enregistrée pour cette mission.',
              back: index == 4,
            ),
            child: Text('Étape suivante • ${states[steps[index + 1]]}'),
          ),
          TextButton(
            onPressed: () => edit(
              'Annuler la mission ?',
              'advance',
              {...keyOf(m), 'status': 'CANCELLED'},
              warning:
                  'Le SOS restera accepté en attente d’une autre ambulance.',
              back: true,
            ),
            child: const Text('Annuler la mission'),
          ),
        ],
      ];
    }

    final v = vehicles.where((x) => x['id'] == id).firstOrNull;
    if (v == null) return [missing];
    final busy = v['status'] == 'ASSIGNED';
    final mission = active(v);
    final log = VehicleLog.from(data, v);
    if (logSections.containsKey(page)) {
      return [
        LogPage(
          log: log,
          section: page,
          vehicle: v,
          admin: admin,
          writable: writable,
          submit: (title, body, warning) =>
              edit(title, 'logbook', {...keyOf(v), ...body}, warning: warning),
        ),
      ];
    }
    final slots = page == 'slots';
    if (slots || page == 'equipment') {
      final now = DateTime.now();
      final rows = data
          .rows(page)
          .where((r) => r['ambulance_id'] == id)
          .toList();
      void editor([Item? row]) => edit(
        slots ? 'Créneau • heure locale' : 'Équipement',
        slots ? 'slot' : 'equipment',
        {
          ...keyOf(row),
          'ambulanceId': id,
          if (slots) ...{
            'startAt': row?['start_at'],
            'endAt': row?['end_at'],
            'note': row?['note'],
          } else ...{
            'name': row?['name'],
            'quantity': row?['quantity'] ?? 1,
            'operational': row?['operational'] != 0,
            'checkedAt': row?['checked_at'],
          },
        },
      );
      items.add(VehicleBanner(v));
      items.add(
        ServiceSummary(
          rows,
          slots: slots,
          now: now,
          add: writable ? () => editor() : null,
        ),
      );
      for (final r in rows) {
        items.add(
          ServiceEntry(
            r,
            key: ValueKey(r['id']),
            slots: slots,
            now: now,
            edit: writable ? () => editor(r) : null,
            remove: !writable
                ? null
                : () => edit(
                    'Confirmer la suppression ?',
                    slots ? 'deleteSlot' : 'deleteEquipment',
                    {...keyOf(r), 'ambulanceId': id},
                    warning: slots
                        ? 'Ce créneau sera supprimé sans modifier les missions.'
                        : 'Retirer cet équipement du véhicule.',
                  ),
          ),
        );
      }
      if (rows.isEmpty) {
        items.add(
          FleetReveal(
            tile(
              slots ? 'Aucun créneau' : 'Inventaire vide',
              slots
                  ? 'Aucun horaire enregistré pour ce véhicule.'
                  : 'Aucun équipement enregistré pour ce véhicule.',
              slots ? Icons.event_outlined : Icons.inventory_2_outlined,
              null,
            ),
          ),
        );
      }
      return items;
    }
    final repair = v['status'] == 'MAINTENANCE';
    final offline = v['status'] == 'OUT_OF_SERVICE';
    void maintain() => edit(
      repair ? 'Modifier la panne' : 'Mettre en maintenance',
      'availability',
      {...keyOf(v), 'status': 'MAINTENANCE', 'reason': v['maintenance_reason']},
      warning:
          'Le véhicule sera exclu des départs et de la carte des disponibilités jusqu’à sa remise en service.',
    );
    Widget fault() => FleetReveal(
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.colors.warningTint,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: context.colors.warning.withValues(alpha: .3),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.handyman_outlined, color: context.colors.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Intervention en cours',
                    style: TextStyle(
                      color: context.colors.warning,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    v['maintenance_reason']?.toString() ??
                        'Motif non renseigné',
                    style: TextStyle(color: context.colors.ink),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Indisponible pour les missions SOS',
                    style: TextStyle(
                      color: context.colors.warning,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (writable)
              IconButton(
                tooltip: 'Modifier la panne',
                onPressed: maintain,
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
        ),
      ),
    );
    if (page == 'availability') {
      return [
        VehicleBanner(v),
        const SizedBox(height: 16),
        if (mission != null)
          MissionStrip(mission, () => open('mission', mission['id'])),
        if (repair)
          fault()
        else
          FleetReveal(
            tile(
              busy
                  ? 'Véhicule en mission'
                  : v['status'] != 'AVAILABLE'
                  ? 'Hors service'
                  : agent(v) == null
                  ? 'Ambulancier requis'
                  : 'Prête à intervenir',
              busy
                  ? 'La disponibilité sera rétablie à la clôture de la mission.'
                  : v['status'] != 'AVAILABLE'
                  ? 'Ce véhicule ne peut pas être affecté à un SOS. Il est exclu de la carte des disponibilités.'
                  : agent(v) == null
                  ? 'Ouvrez la rubrique Ambulanciers de la fiche du véhicule pour choisir un conducteur.'
                  : 'Ce véhicule peut être affecté à un SOS.',
              offline
                  ? Icons.block_rounded
                  : busy
                  ? Icons.lock_outline
                  : Icons.info_outline,
              null,
              offline: offline,
            ),
          ),
        if (agent(v) != null)
          FleetReveal(
            tile(
              'Ambulancier',
              agent(v)!['full_name'].toString(),
              Icons.badge_outlined,
              null,
            ),
          ),
        const SizedBox(height: 10),
        if (!busy && writable && !repair) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xffa43c0c),
              foregroundColor: Colors.white,
            ),
            onPressed: maintain,
            icon: const Icon(Icons.build_outlined),
            label: const Text('Mettre en maintenance'),
          ),
          const SizedBox(height: 10),
        ],
        if (!busy && writable)
          for (final k in ['AVAILABLE', if (!repair) 'OUT_OF_SERVICE'])
            if (k != v['status'])
              action(
                k == 'AVAILABLE'
                    ? 'Remettre en service'
                    : 'Mettre hors service',
                k == 'AVAILABLE'
                    ? Icons.check_circle_outline
                    : Icons.build_outlined,
                () => edit(
                  'Changer la disponibilité ?',
                  'availability',
                  {...keyOf(v), 'status': k},
                  warning: repair
                      ? 'Confirmez que la réparation est terminée. Le motif de maintenance sera effacé.'
                      : states[k],
                  back: !repair,
                ),
              ),
      ];
    }
    final team = crew(v);
    final drivers = crewOptions(data, id)['userId']!;
    final driver = agent(v);
    void chooseDriver() {
      if (drivers.isEmpty) {
        edit('Ajouter un ambulancier', 'createAndAssign', {
          ...keyOf(v),
          'teamId': v['team_id'],
          'name': '',
          'professionalId': '',
          'qualification': null,
          'approved': true,
        });
        return;
      }
      edit(
        'Affecter un ambulancier',
        'assign',
        {...keyOf(v), 'teamId': v['team_id'], 'userId': v['paramedic_user_id']},
        choices: {'userId': drivers},
      );
    }

    final assignCrew = admin && !busy
        ? () => edit('Affecter une équipe et un ambulancier', 'assign', {
            ...keyOf(v),
            'teamId': v['team_id'] ?? -1,
            'userId': v['paramedic_user_id'],
          }, choices: crewOptions(data, id))
        : null;
    return [
      VehicleBanner(v),
      if (v['qr_key'] case final String code) VehicleQrTile(code),
      const SizedBox(height: 14),
      if (repair) fault(),
      if (mission != null) ...[
        MissionStrip(mission, () => open('mission', mission['id'])),
        const SizedBox(height: 10),
      ],
      if (dispatch &&
          !busy &&
          v['status'] == 'AVAILABLE' &&
          agent(v) != null &&
          requests.isNotEmpty)
        FilledButton.icon(
          icon: const Icon(Icons.add_road),
          label: const Text('Affecter à un SOS'),
          onPressed: () => edit(
            'Nouvelle mission',
            'reserve',
            {...keyOf(v), 'sosId': null},
            choices: {
              'sosId': {
                for (final r in requests)
                  r['id'] as int:
                      '${r['address'] ?? 'Position GPS'} · ${missionTime(r['created_at'])}',
              },
            },
            after: 'mission',
          ),
        ),
      tile(
        'Disponibilité',
        v['status'] == 'AVAILABLE' && agent(v) == null
            ? 'Départ bloqué'
            : label(v),
        offline ? Icons.block_rounded : Icons.traffic_outlined,
        () => open('availability', id),
        offline: offline,
      ),
      tile(
        team == null ? 'Équipe médicale' : 'Équipe · ${team['name']}',
        team == null ? 'Aucune équipe affectée' : roster(team),
        Icons.groups_outlined,
        assignCrew,
      ),
      if (driver != null || admin && !busy)
        tile(
          'Ambulanciers',
          driver != null
              ? driver['full_name'].toString()
              : drivers.isEmpty
              ? 'Créer et affecter un ambulancier'
              : 'Choisir un ambulancier · ${drivers.length} disponible${drivers.length == 1 ? '' : 's'}',
          driver == null ? Icons.person_add_alt_1 : Icons.badge_outlined,
          admin && !busy ? chooseDriver : null,
        ),
      for (final entry in logSections.entries)
        tile(entry.value, log.summary(entry.key), switch (entry.key) {
          'fuel' => Icons.local_gas_station_outlined,
          'reading' => Icons.speed_rounded,
          _ => Icons.build_outlined,
        }, () => open(entry.key, id)),
      for (final k in ['equipment', 'slots'])
        tile(
          titles[k]!,
          '${data.rows(k).where((r) => r['ambulance_id'] == id).length} entrée(s)',
          k == 'slots' ? Icons.event : Icons.medical_services_outlined,
          () => open(k, id),
        ),
      tile(
        'Boussole',
        'Cap indicatif à plat',
        Icons.explore_outlined,
        () => open('compass'),
      ),
      group([
        if (writable)
          action('Modifier', Icons.edit_outlined, () => vehicleForm(v)),
        if (admin && !busy)
          action(
            'Archiver',
            Icons.archive_outlined,
            () => edit(
              'Archiver ${v['label']} ?',
              'archive',
              keyOf(v),
              warning:
                  'L’agent sera libéré. Les missions passées restent enregistrées.',
              back: true,
            ),
          ),
      ]),
    ];
  }
}
