import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'fleet_visuals.dart';
import 'service_cards.dart';
import 'repository.dart';

String missionTime(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return 'Heure non renseignée';
  return '${dayLabel(date)} · ${hourLabel(date)}';
}

class MissionsBoard extends StatefulWidget {
  const MissionsBoard({
    super.key,
    required this.data,
    required this.onRequest,
    required this.onMission,
    required this.available,
  });
  final Item data;
  final int available;
  final ValueChanged<Item> onRequest, onMission;
  @override
  State<MissionsBoard> createState() => _MissionsBoardState();
}

class _MissionsBoardState extends State<MissionsBoard> {
  int? selected;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dispatch = widget.data['dispatcher'] == true;
    final missions = widget.data.rows('missions');
    final groups = [
      widget.data.rows('requests'),
      missions.where((m) => m['active_flag'] != null).toList(),
      missions.where((m) => m['active_flag'] == null).toList(),
    ];
    final index = selected ?? (dispatch && groups.first.isNotEmpty ? 0 : 1);
    const names = ['À affecter', 'En cours', 'Historique'];
    const icons = [
      Icons.add_location_alt_outlined,
      Icons.route_outlined,
      Icons.history,
    ];
    final tones = [c.warning, c.action, c.inkSoft];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FleetBanner(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              hospitalLabel(),
              const SizedBox(height: 12),
              const Text(
                'Suivi des interventions',
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 18,
                runSpacing: 8,
                children: [
                  if (dispatch)
                    Text(
                      'Véhicules disponibles · ${widget.available}',
                      style: const TextStyle(
                        color: Color(0xffffc7b8),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  Text(
                    'Missions en cours · ${groups[1].length}',
                    style: const TextStyle(color: Colors.white),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Actualisation toutes les 15 secondes',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final i in [if (dispatch) 0, 1, if (dispatch) 2])
              ChoiceChip(
                showCheckmark: false,
                selected: index == i,
                avatar: Icon(icons[i], size: 17, color: tones[i]),
                label: Text('${names[i]} · ${groups[i].length}'),
                onSelected: (_) => setState(() => selected = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        AnimatedSwitcher(
          duration: motion(context, 250),
          child: Column(
            key: ValueKey(index),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (groups[index].isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(
                    children: [
                      Icon(icons[index], size: 36, color: c.inkMuted),
                      const SizedBox(height: 12),
                      Text(
                        [
                          'Aucun SOS en attente d’affectation.',
                          'Aucune mission en cours.',
                          'Aucune mission terminée ou annulée.',
                        ][index],
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              for (final entry in groups[index]) card(context, entry, index),
            ],
          ),
        ),
      ],
    );
  }

  Widget card(BuildContext context, Item item, int group) {
    final c = context.colors;
    final pending = group == 0;
    final cancelled = item['status'] == 'CANCELLED';
    final color = pending
        ? c.warning
        : cancelled
        ? c.danger
        : group == 1
        ? c.action
        : c.success;
    final vehicle = widget.data
        .rows('vehicles')
        .where((v) => v['id'] == item['ambulance_id'])
        .firstOrNull;
    final label = item['vehicle_label'] ?? vehicle?['label'];
    final plate = item['plate_number'] ?? vehicle?['plate_number'];
    final place = item['address']?.toString().trim();
    final end = item['completed_at'];
    final status = pending
        ? 'À affecter'
        : states[item['status']] ?? 'État inconnu';
    return FleetReveal(
      key: ValueKey((group, item['id'], item['status'])),
      Card(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.line),
        ),
        child: InkWell(
          onTap: () =>
              pending ? widget.onRequest(item) : widget.onMission(item),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: color, width: 4)),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Demande SOS',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: c.ink,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (group != 2)
                  line(
                    Icons.location_on_outlined,
                    (place == null || place.isEmpty)
                        ? 'Adresse non renseignée'
                        : place,
                    c.ink,
                  ),
                if (!pending)
                  line(
                    Icons.airport_shuttle_outlined,
                    ['Mission', ?label, ?plate].join(' · '),
                    c.ink,
                  ),
                line(
                  Icons.schedule,
                  pending
                      ? "Reçu le ${missionTime(item['created_at'])}"
                      : "Affectée le ${missionTime(item['assigned_at'])}",
                  c.inkMuted,
                ),
                if (end != null)
                  line(
                    Icons.history,
                    "${cancelled ? 'Annulée' : 'Terminée'} le ${missionTime(end)}",
                    c.inkMuted,
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        pending
                            ? (widget.available == 0
                                  ? 'Voir la flotte'
                                  : 'Choisir une ambulance')
                            : group == 1
                            ? 'Suivre la mission'
                            : 'Consulter la mission',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: c.action,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: c.action,
                      size: 19,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget line(IconData icon, String text, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(color: color)),
        ),
      ],
    ),
  );
}
