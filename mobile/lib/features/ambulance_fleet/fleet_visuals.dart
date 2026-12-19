import 'package:flutter/material.dart';
import 'ambulance_image.dart';
import 'repository.dart';
import 'coverage.dart';
import '../../app/theme/app_colors.dart';

Duration motion(BuildContext context, int ms) =>
    Duration(milliseconds: MediaQuery.disableAnimationsOf(context) ? 0 : ms);

class FleetBanner extends StatefulWidget {
  const FleetBanner({
    super.key,
    required this.child,
    this.animate = true,
    this.repair = false,
    this.offline = false,
  });
  final bool offline;
  final bool repair;
  final bool animate;
  final Widget child;
  @override
  State<FleetBanner> createState() => _FleetBannerState();
}

class _FleetBannerState extends State<FleetBanner>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void syncPulse() {
    if (widget.animate &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true)) {
      if (!controller.isAnimating) controller.repeat();
    } else {
      controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    syncPulse();
  }

  @override
  void didUpdateWidget(FleetBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate) syncPulse();
  }

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: widget.offline
          ? const LinearGradient(
              colors: [Color(0xff321728), Color(0xff761c34), Color(0xffa52d36)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : widget.repair
          ? const LinearGradient(
              colors: [Color(0xff402029), Color(0xffa44113)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            )
          : const LinearGradient(
              colors: [Color(0xff102944), Color(0xff115966)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
    ),
    child: Stack(
      children: [
        if (widget.repair)
          Positioned(
            right: -18,
            bottom: -34,
            child: RotationTransition(
              turns: Tween<double>(begin: 0, end: 0.125).animate(controller),
              child: const Icon(
                Icons.settings_rounded,
                color: Color(0x20ffdb99),
                size: 216,
              ),
            ),
          )
        else
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _Pulse(controller, widget.offline),
                  willChange: true,
                ),
              ),
            ),
          ),
        Padding(padding: const EdgeInsets.all(18), child: widget.child),
      ],
    ),
  );
}

class _Pulse extends CustomPainter {
  _Pulse(this.phase, this.offline) : super(repaint: phase);
  final bool offline;
  final Animation<double> phase;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()
      ..color = const Color(0x0fffffff)
      ..style = PaintingStyle.stroke;
    for (double i = w; i > w * .4; i -= 24) {
      canvas.drawLine(Offset(i, 0), Offset(i, h), p);
    }
    for (double i = 0; i < h; i += 24) {
      canvas.drawLine(Offset(w * .40, i), Offset(w, i), p);
    }
    canvas.save();
    final left = w * (w < 540 ? 0.28 : 0.36);
    final width = w - left;
    final period = width.clamp(175.0, 360.0);
    final amplitude = (h * .26).clamp(10.0, 44.0);
    canvas.clipRect(Rect.fromLTWH(left, 0, width, h));
    canvas.translate(left, h * .54);
    final path = Path();
    // Identical adjacent cycles meet on the baseline at every wrap.
    for (double x = -phase.value * period; x < width; x += period) {
      path
        ..moveTo(x, 0)
        ..lineTo(x + period * .22, 0)
        ..lineTo(x + period * .26, -amplitude * .25)
        ..lineTo(x + period * .30, amplitude * .32)
        ..lineTo(x + period * .36, -amplitude)
        ..lineTo(x + period * .41, amplitude * .70)
        ..lineTo(x + period * .46, -amplitude * .18)
        ..lineTo(x + period * .5, 0)
        ..lineTo(x + period, 0);
    }
    p
      ..color = Colors.white
      ..strokeJoin = StrokeJoin.round
      ..shader = LinearGradient(
        colors: offline
            ? const [
                Color(0x00ff9990),
                Color(0xbaffafa0),
                Color(0x85ff9185),
                Color(0x30ff9284),
              ]
            : const [
                Color(0x0054efce),
                Color(0x9079f9dc),
                Color(0x6054efce),
                Color(0x2054efce),
              ],
        stops: const [0, .26, .68, 1],
      ).createShader(Rect.fromLTWH(0, -amplitude, width, 2 * amplitude));
    canvas.drawPath(path, p..strokeWidth = 2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Pulse old) =>
      phase != old.phase || offline != old.offline;
}

Widget hospitalLabel() => const Row(
  mainAxisSize: MainAxisSize.min,
  children: [
    Icon(Icons.local_hospital_outlined, size: 16, color: Color(0xff91eddc)),
    SizedBox(width: 6),
    Text(
      'HÔPITAL X',
      style: TextStyle(
        fontSize: 11,
        letterSpacing: 1.6,
        fontWeight: FontWeight.bold,
        color: Color(0xff91eddc),
      ),
    ),
  ],
);

class VehicleBanner extends StatelessWidget {
  const VehicleBanner(this.v, {super.key});
  final Item v;
  @override
  Widget build(BuildContext context) {
    final style = v['body_style'] as String? ?? 'VAN';
    final repair = v['status'] == 'MAINTENANCE';
    final offline = v['status'] == 'OUT_OF_SERVICE';
    final assigned = v['status'] == 'ASSIGNED';
    final status = repair
        ? 'En maintenance'
        : ready(v)
        ? 'Disponible'
        : assigned
        ? 'En mission'
        : v['status'] == 'AVAILABLE'
        ? null
        : 'Hors service';
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (offline)
          const Row(
            children: [
              Icon(Icons.block_rounded, color: Color(0xffffcbc5), size: 20),
              SizedBox(width: 7),
              Flexible(
                child: Text(
                  'DÉPART BLOQUÉ',
                  style: TextStyle(
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: Color(0xffffcbc5),
                  ),
                ),
              ),
            ],
          )
        else if (repair)
          const Row(
            children: [
              Icon(Icons.build_circle_outlined, color: Color(0xffffce83)),
              SizedBox(width: 7),
              Flexible(
                child: Text(
                  'ATELIER  ·  HÔPITAL X',
                  style: TextStyle(
                    color: Color(0xffffdb9b),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          )
        else
          hospitalLabel(),
        const SizedBox(height: 10),
        Text(
          v['label'] as String,
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        Text(
          "${v['plate_number']}  ·  ${bodyStyles[style]}  ·  ${states[v['vehicle_type']]}",
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (status != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: offline
                      ? const Color(0xffffd5cf)
                      : assigned
                      ? const Color(0xffcde7ff)
                      : ready(v)
                      ? const Color(0xffa6f3df)
                      : const Color(0xffffe5bf),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xff102944),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            if (v['governorate'] != null)
              Text(
                "Secteur · ${v['governorate']}",
                style: const TextStyle(color: Colors.white),
              ),
          ],
        ),
      ],
    );
    final car = TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: motion(context, 800),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => FractionalTranslation(
        translation: Offset(.65 * t, 0),
        child: Opacity(opacity: 1 - t, child: child),
      ),
      child: AmbulanceImage(bodyStyle: style, height: 168, transparent: true),
    );
    return FleetBanner(
      key: ValueKey((repair, offline)),
      offline: offline,
      repair: repair,
      child: LayoutBuilder(
        builder: (_, b) => b.maxWidth >= 540
            ? Row(
                children: [
                  Expanded(flex: 5, child: info),
                  Expanded(flex: 6, child: car),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [car, info],
              ),
      ),
    );
  }
}

class MissionStrip extends StatelessWidget {
  const MissionStrip(this.m, this.open, {super.key});
  final Item m;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const steps = [
      'ASSIGNED',
      'EN_ROUTE',
      'ON_SITE',
      'TRANSPORTING',
      'ARRIVED',
      'COMPLETED',
    ];
    final step = steps.indexOf(m['status'] as String) + 1;
    return Material(
      color: c.actionTint,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.route_outlined, color: c.action),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "SOS  ·  ${states[m['status']]}",
                      style: TextStyle(
                        color: c.onActionTint,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: c.action),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                "Mission  ·  ${localTime(m['assigned_at'])}  ·  Étape $step/${steps.length}",
                style: TextStyle(color: c.onActionTint, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: step.toDouble()),
                duration: motion(context, 850),
                curve: Curves.easeOutCubic,
                builder: (_, value, _) => Row(
                  children: [
                    for (int i = 0; i < steps.length; i++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: LinearProgressIndicator(
                            value: (value - i).clamp(0, 1),
                            color: c.action,
                            backgroundColor: c.action.withValues(alpha: .15),
                            borderRadius: BorderRadius.circular(8),
                            minHeight: 6,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
