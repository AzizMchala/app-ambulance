import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'fleet_visuals.dart';
import 'repository.dart';

class FleetReveal extends StatelessWidget {
  const FleetReveal(this.child, {super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: motion(context, 460),
    curve: Curves.easeOutCubic,
    builder: (_, t, content) => Transform.translate(
      offset: Offset(0, 18 * (1 - t)),
      child: Opacity(opacity: t, child: content),
    ),
    child: child,
  );
}

String dayLabel(DateTime d) {
  const months = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String hourLabel(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
DateTime _date(dynamic s) => DateTime.parse(s as String).toLocal();

class ServiceSummary extends StatelessWidget {
  const ServiceSummary(
    this.rows, {
    required this.slots,
    required this.now,
    this.add,
    super.key,
  });
  final List<Item> rows;
  final bool slots;
  final DateTime now;
  final VoidCallback? add;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    int units(Item r) => slots ? 1 : r['quantity'] as int;
    final total = rows.fold<int>(0, (n, r) => n + units(r));
    final count = rows
        .where(
          (r) =>
              slots ? _date(r['end_at']).isAfter(now) : r['operational'] == 1,
        )
        .fold<int>(0, (n, r) => n + units(r));
    final title = slots ? 'Planning' : 'Inventaire';
    final subtitle = slots
        ? 'En cours ou à venir · heure locale'
        : 'Unités opérationnelles';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        runSpacing: 12,
        spacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 54,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          begin: 0,
                          end: total == 0 ? 0 : count / total,
                        ),
                        duration: motion(context, 840),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => CircularProgressIndicator(
                          value: v,
                          color: slots ? c.action : c.success,
                          backgroundColor: c.line,
                          strokeCap: StrokeCap.round,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(6),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$count/$total',
                          style: TextStyle(
                            color: c.ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: c.ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(color: c.inkMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (add != null)
            FilledButton.icon(
              onPressed: add,
              icon: const Icon(Icons.add),
              label: Text(
                slots ? 'Ajouter un créneau' : 'Ajouter un équipement',
              ),
            ),
        ],
      ),
    );
  }
}

class ServiceEntry extends StatelessWidget {
  const ServiceEntry(
    this.row, {
    required this.slots,
    required this.now,
    this.edit,
    this.remove,
    super.key,
  });
  final Item row;
  final bool slots;
  final DateTime now;
  final VoidCallback? edit, remove;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final start = slots ? _date(row['start_at']) : null;
    final end = slots ? _date(row['end_at']) : null;
    final past = slots && !now.isBefore(end!);
    final future = slots && now.isBefore(start!);
    final good = row['operational'] == 1;
    final tone = slots
        ? (past
              ? c.inkMuted
              : future
              ? c.action
              : c.success)
        : good
        ? c.success
        : c.warning;
    final status = slots
        ? (past
              ? 'Terminé'
              : future
              ? 'À venir'
              : 'En cours')
        : good
        ? 'Opérationnel'
        : 'À réparer';
    final checked = row['checked_at'];
    final note = row['note']?.toString().trim() ?? '';
    Widget stamp(DateTime d) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          hourLabel(d),
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: c.ink,
          ),
        ),
        Text(dayLabel(d), style: TextStyle(color: c.inkMuted, fontSize: 12)),
      ],
    );
    return FleetReveal(
      Card(
        margin: const EdgeInsets.only(bottom: 12),
        elevation: 0,
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: edit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 10, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: tone.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            slots
                                ? Icons.schedule
                                : good
                                ? Icons.check_circle_outline
                                : Icons.build_outlined,
                            color: tone,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            status,
                            style: TextStyle(
                              color: tone,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (edit != null)
                          IconButton(
                            tooltip: 'Modifier',
                            onPressed: edit,
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 19,
                              color: c.action,
                            ),
                          ),
                        if (remove != null)
                          IconButton(
                            tooltip: 'Supprimer',
                            onPressed: remove,
                            icon: Icon(
                              Icons.delete_outline,
                              size: 20,
                              color: c.danger,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (slots) ...[
                  Row(
                    children: [
                      Flexible(child: stamp(start!)),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(child: Divider(indent: 10, color: tone)),
                            Icon(
                              Icons.arrow_forward_ios_rounded,
                              size: 13,
                              color: tone,
                            ),
                            const SizedBox(width: 10),
                          ],
                        ),
                      ),
                      Flexible(child: stamp(end!)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TweenAnimationBuilder<double>(
                    tween: Tween(
                      begin: 0,
                      end:
                          (now.difference(start).inMilliseconds /
                                  end.difference(start).inMilliseconds)
                              .clamp(0.0, 1.0),
                    ),
                    duration: motion(context, 700),
                    builder: (_, t, _) => LinearProgressIndicator(
                      value: t,
                      backgroundColor: c.line,
                      color: tone,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  if (note.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(note),
                    ),
                ] else
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.actionTint,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.medical_services_outlined,
                          color: c.action,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row['name'] as String,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 18,
                                color: c.ink,
                              ),
                            ),
                            Text(
                              checked == null
                                  ? 'Contrôle non renseigné'
                                  : 'Contrôle du ${dayLabel(_date(checked))} à ${hourLabel(_date(checked))}',
                              style: TextStyle(color: c.inkMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        " × ${row['quantity']}",
                        style: TextStyle(
                          color: c.ink,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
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
}
