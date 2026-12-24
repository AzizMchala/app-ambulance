import 'vehicle_log.dart';
import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_icons.dart';
import 'coverage.dart';
import 'fleet_visuals.dart';
import 'ambulance_image.dart';
import 'repository.dart';

class FleetDashboard extends StatefulWidget {
  const FleetDashboard({
    super.key,
    required this.data,
    required this.open,
    required this.add,
    required this.requests,
  });
  final Item data;
  final void Function(String, [dynamic]) open;
  final VoidCallback add, requests;
  @override
  State<FleetDashboard> createState() => _DashboardState();
}

class _DashboardState extends State<FleetDashboard> {
  String? region;
  String status = '';
  final search = TextEditingController();
  final scroll = ScrollController();
  final listKey = GlobalKey();
  @override
  void dispose() {
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  void resetScroll() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void select(String? name) {
    resetScroll();
    setState(() {
      region = name;
      search.clear();
      status = '';
    });
    if (name != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final panel = listKey.currentContext;
        if (panel != null) {
          Scrollable.ensureVisible(
            panel,
            duration: const Duration(milliseconds: 260),
            alignment: .16,
          );
        }
      });
    }
  }

  Widget metric(
    String title,
    String value,
    IconData icon,
    double ratio,
    Color color,
  ) {
    final c = context.colors;
    return Expanded(
      child: section(
        Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .11),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 19, color: color),
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AnimatedSwitcher(
                        duration: motion(context, 320),
                        child: Text(
                          value,
                          key: ValueKey(value),
                          style: TextStyle(
                            color: c.ink,
                            fontWeight: FontWeight.w800,
                            fontSize: 24,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: TextStyle(
                    color: c.inkSoft,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 9),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: ratio),
                duration: motion(context, 800),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 4,
                  color: color,
                  backgroundColor: color.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget section(Widget child) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: context.colors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: context.colors.line),
    ),
    child: child,
  );

  Widget row(Item v, String? name) {
    final c = context.colors;
    final repair = v['status'] == 'MAINTENANCE';
    final offline = v['status'] == 'OUT_OF_SERVICE';
    final (state, color, background) = switch (v['status']) {
      'AVAILABLE' when ready(v) => ('Disponible', c.success, c.successTint),
      'AVAILABLE' => ('Départ bloqué', c.warning, c.surface),
      'ASSIGNED' => ('En mission', c.action, c.actionTint),
      'MAINTENANCE' => ('Maintenance', c.warning, c.warningTint),
      _ => ('Hors service', c.danger, c.dangerTint),
    };
    return Material(
      color: background,
      child: InkWell(
        hoverColor: color.withValues(alpha: .07),
        onTap: () => widget.open('vehicle', v['id']),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
          child: Row(
            children: [
              AmbulanceImage(
                thumbnail: true,
                bodyStyle: v['body_style'] as String? ?? 'VAN',
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v['label'] as String,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${v['plate_number']}  ·  ${v['governorate'] ?? 'Non localisée'}',
                      style: TextStyle(fontSize: 12, color: c.inkMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (name != null)
                      Text(
                        name,
                        style: TextStyle(fontSize: 12, color: c.inkMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: color.withValues(alpha: .09),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      offline
                          ? Icons.block_rounded
                          : repair
                          ? Icons.build_rounded
                          : Icons.circle,
                      size: repair || offline ? 13 : 6,
                      color: color,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      state,
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 17, color: c.inkMuted),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fleet = widget.data.rows('vehicles');
    final reminders = <({Item car, String kind, String text})>[];
    final byVehicle = <int, List<Item>>{};
    if (widget.data['logbook'] != null) {
      for (final row in widget.data.rows('logbook')) {
        byVehicle.putIfAbsent(row['ambulance_id'] as int, () => []).add(row);
      }
    }
    for (final v in fleet) {
      final log = VehicleLog(byVehicle[v['id']] ?? []);
      for (final kind in log.reminders) {
        reminders.add((car: v, kind: kind, text: log.alerts(kind).join(' · ')));
      }
    }
    final counts = coverage(fleet);
    final covered = counts.values.where((n) => n > 0).length;
    final available = fleet.where(ready).length;
    final busy = fleet.where((v) => v['status'] == 'ASSIGNED').length;
    final teams = {
      for (final t in widget.data.rows('teams')) t['id']: t['name'] as String,
    };
    final agents = {
      for (final p in widget.data.rows('profiles'))
        p['user_id']: p['full_name'] as String,
    };
    final pending = widget.data.rows('requests').length;
    final term = search.text.trim().toLowerCase();
    final shown = fleet
        .where(
          (v) =>
              (region == null || v['governorate'] == region) &&
              (status.isEmpty ||
                  (status == 'AVAILABLE'
                      ? ready(v)
                      : status == 'OTHER'
                      ? !ready(v) &&
                            v['status'] != 'ASSIGNED' &&
                            v['status'] != 'MAINTENANCE'
                      : v['status'] == status)) &&
              "${v['label']} ${v['plate_number']} ${v['governorate'] ?? ''} ${teams[v['team_id']] ?? ''} ${agents[v['paramedic_user_id']] ?? ''}"
                  .toLowerCase()
                  .contains(term),
        )
        .toList();
    Widget link(String label, IconData icon, VoidCallback onTap) =>
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: Colors.white.withValues(alpha: .11),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          onPressed: onTap,
          icon: Icon(icon, size: 18),
          label: Text(label),
        );
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 700;
        final mapWidth = wide
            ? (box.maxWidth * .51).clamp(337.0, 550.0)
            : box.maxWidth.clamp(0.0, 500.0);
        final map = section(
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
                child: Row(
                  children: [
                    Icon(Icons.map_outlined, color: c.action, size: 22),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Carte des disponibilités',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (region != null)
                      IconButton(
                        tooltip: 'Toutes les régions',
                        icon: const Icon(Icons.close),
                        onPressed: () => select(null),
                      ),
                  ],
                ),
              ),
              TunisiaMap(counts: counts, selected: region, onSelect: select),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        for (final entry in {
                          'Disponible': c.success,
                          'Sans couverture': c.warning,
                        }.entries)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.circle, size: 10, color: entry.value),
                              const SizedBox(width: 5),
                              Text(
                                entry.key,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Secteurs de rattachement • simulation sans GPS en direct',
                      style: TextStyle(fontSize: 11, color: c.inkMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
        final list = section(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${region ?? 'Véhicules'}  ·  ${shown.length}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (region != null)
                      TextButton(
                        onPressed: () => select(null),
                        child: const Text('Tout afficher'),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextField(
                  controller: search,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: c.action.withValues(alpha: .045),
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: 'Ville, plaque ou équipe',
                    suffixIcon: term.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              resetScroll();
                              setState(search.clear);
                            },
                            icon: const Icon(Icons.close),
                          ),
                  ),
                  onChanged: (_) {
                    resetScroll();
                    setState(() {});
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Wrap(
                  spacing: 6,
                  children: [
                    for (final e in const {
                      '': 'Toutes',
                      'AVAILABLE': 'Disponibles',
                      'ASSIGNED': 'En mission',
                      'MAINTENANCE': 'Maintenance',
                      'OTHER': 'Autres',
                    }.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selectedColor: c.action,
                        backgroundColor: c.surface,
                        side: BorderSide(
                          color: status == e.key ? c.action : c.line,
                        ),
                        shape: const StadiumBorder(),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          color: status == e.key ? c.onAction : c.inkSoft,
                        ),
                        padding: EdgeInsets.zero,
                        showCheckmark: false,
                        selected: status == e.key,
                        onSelected: (_) {
                          resetScroll();
                          setState(() => status = e.key);
                        },
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: c.line),
              Expanded(
                child: shown.isEmpty
                    ? Center(
                        child: Text(
                          'Aucun véhicule pour cette sélection.',
                          style: TextStyle(color: c.inkMuted),
                        ),
                      )
                    : Scrollbar(
                        controller: scroll,
                        child: ListView.separated(
                          controller: scroll,
                          itemCount: shown.length,
                          separatorBuilder: (_, i) => Divider(
                            height: 1,
                            indent: 15,
                            endIndent: 15,
                            color: c.line,
                          ),
                          itemBuilder: (_, i) => row(
                            shown[i],
                            teams[shown[i]['team_id']] ??
                                agents[shown[i]['paramedic_user_id']],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FleetBanner(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  hospitalLabel(),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    runSpacing: 8,
                    children: [
                      Text(
                        'Parc ambulancier',
                        style: const TextStyle(
                          fontSize: 23,
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (widget.data['admin'] == true)
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xff94f4da),
                            foregroundColor: const Color(0xff103044),
                          ),
                          onPressed: widget.add,
                          icon: const Icon(Icons.add),
                          label: const Text('Ambulance'),
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 7,
                    runSpacing: 4,
                    children: [
                      link(
                        'Équipe',
                        Icons.groups_outlined,
                        () => widget.open('profiles'),
                      ),
                      link(
                        'Missions${pending > 0 ? ' ($pending)' : ''}',
                        Icons.route_outlined,
                        () => widget.open('missions'),
                      ),
                      link(
                        'Statistiques',
                        Icons.show_chart_rounded,
                        () => widget.open('statistics'),
                      ),
                      link(
                        'Demandes',
                        Icons.emergency_outlined,
                        widget.requests,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (reminders.isNotEmpty)
              Card(
                color: c.warningTint,
                elevation: 0,
                margin: const EdgeInsets.only(top: 12),
                child: ExpansionTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: c.warning,
                  ),
                  title: Text('Échéances à surveiller · ${reminders.length}'),
                  subtitle: Text(
                    "${reminders.first.car['label']} · ${logTypes[reminders.first.kind]!.$1} · ${reminders.first.text}",
                  ),
                  children: [
                    for (final r in reminders)
                      ListTile(
                        title: Text(
                          "${r.car['label']} · ${logTypes[r.kind]!.$1}",
                        ),
                        subtitle: Text(r.text),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => widget.open('maintenance', r.car['id']),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                metric(
                  'Gouvernorats',
                  '$covered/24',
                  Icons.public,
                  covered / 24,
                  c.action,
                ),
                const SizedBox(width: 8),
                metric(
                  'Disponibles',
                  '$available',
                  PhosphorIconsLight.ambulance,
                  fleet.isEmpty ? 0 : available / fleet.length,
                  c.success,
                ),
                const SizedBox(width: 8),
                metric(
                  'En mission',
                  '$busy',
                  Icons.route_outlined,
                  fleet.isEmpty ? 0 : busy / fleet.length,
                  c.warning,
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: mapWidth, child: map),
                  const SizedBox(width: 14),
                  Expanded(
                    child: SizedBox(
                      height: mapWidth * 514 / 480 + 122,
                      child: list,
                    ),
                  ),
                ],
              )
            else ...[
              Center(
                child: SizedBox(width: mapWidth, child: map),
              ),
              const SizedBox(height: 12),
              SizedBox(key: listKey, height: 480, child: list),
            ],
          ],
        );
      },
    );
  }
}
