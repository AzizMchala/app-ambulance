import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import 'fleet_visuals.dart';
import 'mission_activity.dart';
import 'repository.dart';
import 'service_cards.dart';

final _periods = {
  Duration(minutes: 30): '30 min',
  Duration(hours: 1): '1 h',
  Duration(days: 1): '24 h',
  Duration(days: 7): '7 j',
  Duration(days: 30): '30 j',
};

String _value(double total, ActivityMetric metric) {
  if (metric == ActivityMetric.completed) {
    return '${total.toInt()} mission${total == 1 ? '' : 's'}';
  }
  if (total <= 0) return '0 h';
  final hours = total / Duration.secondsPerHour;
  if (hours < .01) return '< 0,01 h';
  return "${hours.toStringAsFixed(2).replaceAll('.', ',')} h";
}

class FleetStatistics extends StatefulWidget {
  const FleetStatistics({required this.data, required this.now, super.key});
  final Item data;
  final DateTime now;
  @override
  State<FleetStatistics> createState() => _FleetStatisticsState();
}

class _FleetStatisticsState extends State<FleetStatistics> {
  Duration period = _periods.keys.first;
  ActivityMetric metric = ActivityMetric.duration;
  int? selected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lines = missionActivity(
      widget.data,
      now: widget.now,
      period: period,
      metric: metric,
    );
    final focus = lines.where((s) => s.vehicle['id'] == selected).firstOrNull;
    final visible = focus == null ? lines.take(3).toList() : [focus];
    final dark = Theme.of(context).brightness == Brightness.dark;
    final palette = [
      dark ? const Color(0xffff8a75) : const Color(0xffd9432c),
      dark ? const Color(0xff5cc79a) : const Color(0xff14724f),
      dark ? const Color(0xffe9be6c) : const Color(0xff8a5a00),
    ];
    // Garder la couleur d'un véhicule quand les trois premiers changent d'ordre.
    final keys = lines.take(3).map((line) => line.vehicle['id'] as int).toList()
      ..sort();
    final colors = [
      for (final line in visible)
        palette[math.max(0, keys.indexOf(line.vehicle['id'] as int))],
    ];
    final leader = lines.firstOrNull;
    final empty = leader == null || leader.total == 0;
    final tied = lines.length > 1 && lines[0].total == lines[1].total;
    final completed = metric == ActivityMetric.completed;
    final headline = focus != null
        ? "${focus.vehicle['label']} · ${_value(focus.total, metric)}"
        : empty
        ? (completed ? 'Aucune mission terminée' : 'Aucune affectation')
        : tied
        ? 'En tête à égalité · ${_value(leader.total, metric)}'
        : 'En tête · ${leader.vehicle['label']} · ${_value(leader.total, metric)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FleetBanner(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              hospitalLabel(),
              const SizedBox(height: 8),
              const Text(
                'Activité de la flotte',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 23,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                headline,
                style: const TextStyle(
                  color: Color(0xffffc7b8),
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (lines.isEmpty)
          const Text('Aucune ambulance dans la flotte.')
        else ...[
          Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _MetricSwitch(
                    metric: metric,
                    onChanged: (next) => setState(() => metric = next),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    children: [
                      for (final p in _periods.entries)
                        Semantics(
                          selected: period == p.key,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              backgroundColor: p.key == period
                                  ? c.actionTint
                                  : null,
                              foregroundColor: p.key == period
                                  ? c.onActionTint
                                  : c.inkSoft,
                              minimumSize: const Size(42, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                              ),
                              textStyle: context.text.labelMedium?.copyWith(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () => setState(() => period = p.key),
                            child: Text(p.value),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _CurvePanel(
                    key: ValueKey((metric, period, focus?.vehicle['id'])),
                    lines: visible,
                    onSelect: lines.length > 1 && focus == null
                        ? (line) => setState(
                            () => selected = line.vehicle['id'] as int,
                          )
                        : null,
                    colors: colors,
                    metric: metric,
                    period: period,
                    now: widget.now,
                  ),
                  if (focus != null || lines.length > 3)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: focus != null
                          ? TextButton.icon(
                              onPressed: () => setState(() => selected = null),
                              icon: const Icon(Icons.multiline_chart),
                              label: const Text('Comparer'),
                            )
                          : TextButton.icon(
                              onPressed: () => chooseVehicle(lines),
                              icon: const Icon(Icons.search_rounded),
                              label: const Text('Choisir une ambulance'),
                            ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    completed
                        ? 'Missions terminées sur la période, hors annulations.'
                        : 'Heures d’affectation, missions en cours comprises. Hors annulations.',
                    style: context.text.bodySmall?.copyWith(color: c.inkMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> chooseVehicle(List<ActivityLine> lines) async {
    final cars = lines.map((line) => line.vehicle).toList()
      ..sort((a, b) => (a['label'] as String).compareTo(b['label'] as String));
    final id = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListView.builder(
        shrinkWrap: true,
        itemCount: cars.length,
        itemBuilder: (context, index) {
          final car = cars[index];
          return ListTile(
            title: Text(car['label'] as String),
            subtitle: car['governorate'] == null
                ? null
                : Text(car['governorate'] as String),
            onTap: () => Navigator.pop(context, car['id'] as int),
          );
        },
      ),
    );
    if (mounted && id != null) setState(() => selected = id);
  }
}

class _MetricSwitch extends StatelessWidget {
  const _MetricSwitch({required this.metric, required this.onChanged});
  final ActivityMetric metric;
  final ValueChanged<ActivityMetric> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.canvas,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final m in ActivityMetric.values)
            Expanded(
              child: Semantics(
                selected: m == metric,
                child: AnimatedContainer(
                  duration: motion(context, 220),
                  decoration: BoxDecoration(
                    color: m == metric ? c.action : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: m == metric ? c.onAction : c.inkSoft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => onChanged(m),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (MediaQuery.sizeOf(context).width >= 460) ...[
                          Icon(
                            m == ActivityMetric.duration
                                ? Icons.schedule_rounded
                                : Icons.route_outlined,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            m == ActivityMetric.duration
                                ? 'Temps affecté'
                                : 'Nombre de missions',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CurvePanel extends StatefulWidget {
  const _CurvePanel({
    super.key,
    required this.onSelect,
    required this.lines,
    required this.colors,
    required this.now,
    required this.period,
    required this.metric,
  });
  final ValueChanged<ActivityLine>? onSelect;
  final List<ActivityLine> lines;
  final List<Color> colors;
  final DateTime now;
  final Duration period;
  final ActivityMetric metric;

  @override
  State<_CurvePanel> createState() => _CurvePanelState();
}

/// Le modèle conserve les secondes pour le calcul. Les graduations de temps
/// sont des fractions d'heure, même sur une période de 30 minutes.
({double max, List<String> labels}) _axis(double peak, bool count) {
  final factor = count ? 1 : Duration.secondsPerHour;
  final value = peak / factor;
  if (peak == 0) return (max: factor.toDouble(), labels: ['0', '1']);
  final steps = count
      ? const [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0]
      : const [
          .0001,
          .0002,
          .0005,
          .001,
          .002,
          .005,
          .01,
          .02,
          .05,
          .1,
          .2,
          .25,
          .5,
          1.0,
          2.0,
          5.0,
          10.0,
          20.0,
          50.0,
          100.0,
          150.0,
        ];
  final step = steps.firstWhere(
    (n) => n * 5 >= value,
    orElse: () => (value / 5).ceilToDouble(),
  );
  final slots = (value / step).ceil();
  final decimals = step >= 1 ? 0 : step.toString().split('.').last.length;
  return (
    max: slots * step * factor,
    labels: [
      '0',
      for (int i = 1; i <= slots; i++)
        (i * step).toStringAsFixed(decimals).replaceAll('.', ','),
    ],
  );
}

class _CurvePanelState extends State<_CurvePanel>
    with SingleTickerProviderStateMixin {
  double cursor = 1;
  late final _colors = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (animate && !_colors.isAnimating) {
      _colors.repeat();
    } else if (!animate) {
      _colors.stop();
    }
  }

  @override
  void dispose() {
    _colors.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = widget.metric == ActivityMetric.completed;
    final axis = _axis(widget.lines.first.total, count);
    DateTime at(double fraction) =>
        widget.now.subtract(widget.period * (1 - fraction));
    String timeLabel(double fraction) {
      final mark = at(fraction);
      if (widget.period.inDays > 1) return '${mark.day}/${mark.month}';
      if (widget.period.inDays == 1 && (fraction == 0 || fraction == 1)) {
        return '${mark.day}/${mark.month} · ${hourLabel(mark)}';
      }
      return hourLabel(mark);
    }

    String timestamp(double fraction) {
      final mark = at(fraction);
      return '${dayLabel(mark)} · ${hourLabel(mark)}';
    }

    final date = timestamp(cursor);
    final next = math.min(1.0, cursor + .05);
    final previous = math.max(0.0, cursor - .05);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              count ? 'Missions cumulées' : 'Temps cumulé (h)',
              style: context.text.bodySmall?.copyWith(color: c.inkSoft),
            ),
            Text(
              date,
              style: context.text.bodySmall?.copyWith(
                color: c.action,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, box) {
            final labelStyle = context.text.bodySmall!.copyWith(
              color: c.inkMuted,
              fontSize: 11,
            );
            final ticks = box.maxWidth < 380 ? 2 : 4;
            final padding = EdgeInsets.fromLTRB(
              axis.labels.last.length > 4 ? 48 : 34,
              12,
              19,
              30,
            );
            void inspect(Offset p) {
              final x =
                  (p.dx - padding.left) / (box.maxWidth - padding.horizontal);
              setState(() => cursor = x.clamp(0.0, 1.0));
            }

            return Semantics(
              label: 'Évolution sur ${_periods[widget.period]}',
              value: date,
              increasedValue: timestamp(next),
              decreasedValue: timestamp(previous),
              onIncrease: () => setState(() => cursor = next),
              onDecrease: () => setState(() => cursor = previous),
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                onHover: (e) => inspect(e.localPosition),
                onExit: (_) => setState(() => cursor = 1),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (e) => inspect(e.localPosition),
                  onHorizontalDragUpdate: (e) => inspect(e.localPosition),
                  child: SizedBox(
                    width: box.maxWidth,
                    height: box.maxWidth < 380 ? 206 : 242,
                    child: CustomPaint(
                      painter: _GridPainter(
                        padding: padding,
                        style: labelStyle,
                        grid: c.line,
                        yLabels: axis.labels,
                        xLabels: [
                          for (int i = 0; i <= ticks; i++) timeLabel(i / ticks),
                        ],
                      ),
                      child: RepaintBoundary(
                        key: const ValueKey('activity-curves'),
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: 1),
                          duration: motion(context, 900),
                          curve: Curves.easeOutCubic,
                          builder: (_, progress, _) => CustomPaint(
                            painter: _ActivityPainter(
                              padding: padding,
                              phase: _colors,
                              progress: progress,
                              surface: c.surface,
                              cursorColor: c.inkMuted.withValues(alpha: .45),
                              lines: widget.lines,
                              colors: widget.colors,
                              axisMax: axis.max,
                              cursor: cursor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final (index, line) in widget.lines.indexed)
              Material(
                color: widget.colors[index].withValues(alpha: .09),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: widget.onSelect == null
                      ? null
                      : () => widget.onSelect!(line),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.circle,
                          size: 10,
                          color: widget.colors[index],
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            line.vehicle['label'] as String,
                            style: context.text.bodyMedium?.copyWith(
                              color: c.inkSoft,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          _value(line.valueAt(cursor), widget.metric),
                          style: context.text.bodyMedium?.copyWith(
                            color: c.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter({
    required this.padding,
    required this.style,
    required this.grid,
    required this.yLabels,
    required this.xLabels,
  });
  final Color grid;
  final TextStyle style;
  final EdgeInsets padding;
  final List<String> yLabels, xLabels;

  @override
  void paint(Canvas canvas, Size size) {
    final area = padding.deflateRect(Offset.zero & size);
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    void label(String text, double x, double y, {bool right = false}) {
      final t = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      t.paint(
        canvas,
        Offset(
          (x - t.width * (right ? 1 : .5)).clamp(0.0, size.width - t.width),
          y - t.height / 2,
        ),
      );
      t.dispose();
    }

    for (final (i, value) in yLabels.indexed) {
      final y = area.bottom - area.height * i / (yLabels.length - 1);
      canvas.drawLine(Offset(area.left, y), Offset(area.right, y), gridPaint);
      label(value, area.left - 7, y, right: true);
    }
    for (final (i, value) in xLabels.indexed) {
      final x = area.left + area.width * i / (xLabels.length - 1);
      canvas.drawLine(Offset(x, area.top), Offset(x, area.bottom), gridPaint);
      label(value, x, area.bottom + 16);
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.style != style ||
      old.grid != grid ||
      old.xLabels != xLabels ||
      old.yLabels != yLabels;
}

class _ActivityPainter extends CustomPainter {
  _ActivityPainter({
    required this.lines,
    required this.colors,
    required this.axisMax,
    required this.progress,
    required this.cursor,
    required this.cursorColor,
    required this.surface,
    required this.padding,
    required this.phase,
  }) : super(repaint: phase);

  final List<ActivityLine> lines;
  final List<Color> colors;
  final Color surface, cursorColor;
  final double progress, cursor, axisMax;
  final Animation<double> phase;
  final EdgeInsets padding;

  // Le mouvement du dégradé ne nécessite pas de reprojeter tout l’historique.
  Size? _pathSize;
  late List<Path> _paths;
  late Path _fill;

  @override
  void paint(Canvas canvas, Size size) {
    final area = padding.deflateRect(Offset.zero & size);
    Offset project(Offset p) => Offset(
      area.left + area.width * p.dx,
      area.bottom - area.height * p.dy / axisMax,
    );
    if (_pathSize != size) {
      _paths = [
        for (final line in lines)
          Path()..addPolygon(line.points.map(project).toList(), false),
      ];
      _fill = Path.from(_paths.first)
        ..lineTo(area.right, area.bottom)
        ..close();
      _pathSize = size;
    }
    final end = math.min(cursor, progress);
    final x = area.left + area.width * end;
    if (end < 1) {
      canvas.drawLine(
        Offset(x, area.top),
        Offset(x, area.bottom),
        Paint()..color = cursorColor,
      );
    }
    for (final (i, line) in lines.indexed) {
      // Le dégradé circule dans la famille de couleur de chaque véhicule.
      // Seul le tracé est repeint, sans déplacer les données ni les axes.
      final base = colors[i];
      final hue = HSLColor.fromColor(base);
      final accent = hue
          .withHue((hue.hue - 23) % 360)
          .withSaturation(.9)
          .withLightness(hue.lightness < .55 ? .39 : .68)
          .toColor();
      final left = area.left + area.width * (phase.value - 1);
      final shader = ui.Gradient.linear(
        Offset(left, 0),
        Offset(left + area.width, 0),
        [
          base,
          base,
          accent,
          Color.lerp(accent, Colors.white, .16)!,
          accent,
          base,
          base,
        ],
        const [0, .16, .43, .5, .57, .84, 1],
        TileMode.repeated,
      );
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..shader = shader
        ..strokeWidth = 3.2
        ..strokeJoin = StrokeJoin.round;
      canvas.save();
      canvas.clipRect(
        Rect.fromLTRB(
          area.left - 2,
          area.top - 2,
          area.left + area.width * progress + 2,
          area.bottom + 2,
        ),
      );
      if (i == 0) {
        canvas.drawPath(
          _fill,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                base.withValues(alpha: .18),
                accent.withValues(alpha: .025),
              ],
            ).createShader(area),
        );
      }
      canvas.drawPath(_paths[i], stroke);
      canvas.restore();
      final point = project(Offset(end, line.valueAt(end)));
      final pulse = (1 - math.cos(phase.value * 4 * math.pi)) / 2;
      canvas.drawCircle(
        point,
        7 + 4 * pulse,
        Paint()..color = base.withValues(alpha: .18 - .11 * pulse),
      );
      canvas.drawCircle(point, 6, Paint()..color = surface);
      canvas.drawCircle(point, 4.3, Paint()..color = base);
    }
  }

  @override
  bool shouldRepaint(_ActivityPainter old) =>
      old.progress != progress ||
      old.cursor != cursor ||
      old.lines != lines ||
      old.colors != colors ||
      old.phase != phase ||
      old.surface != surface ||
      old.axisMax != axisMax ||
      old.cursorColor != cursorColor;
}
