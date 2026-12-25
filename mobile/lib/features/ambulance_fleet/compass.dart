import 'dart:async';
import 'fleet_visuals.dart';
import '../../core/theme/app_colors.dart';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';

typedef Field = ({double x, double y, double z});

abstract interface class MagnetometerPort {
  Stream<Field> samples();
}

class DeviceMagnetometer implements MagnetometerPort {
  @override
  Stream<Field> samples() => magnetometerEventStream(
    samplingPeriod: const Duration(milliseconds: 100),
  ).map((e) => (x: e.x, y: e.y, z: e.z));
}

class DemoMagnetometer implements MagnetometerPort {
  @override
  Stream<Field> samples() => Stream.periodic(
    const Duration(milliseconds: 100),
    (i) => (x: -25 * math.sin(i / 15), y: 25 * math.cos(i / 15), z: 36.0),
  );
}

double heading(Field f) => (math.atan2(-f.x, f.y) * 180 / math.pi + 360) % 360;
double smooth(double previous, double next) =>
    (previous + 0.22 * ((next - previous + 540) % 360 - 180) + 360) % 360;

class CompassScreen extends StatefulWidget {
  const CompassScreen({super.key});
  @override
  State<CompassScreen> createState() => _CompassState();
}

class _CompassState extends State<CompassScreen> with WidgetsBindingObserver {
  StreamSubscription<Field>? subscription;
  Field? field;
  double? angle;
  double hz = 0;
  bool mock = false, diagnostic = false, running = true, unavailable = false;
  int generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    start();
  }

  void stop() {
    generation++;
    subscription?.cancel();
    subscription = null;
  }

  void start() {
    stop();
    field = null;
    angle = null;
    hz = 0;
    unavailable = false;
    final mark = generation;
    final watch = Stopwatch()..start();
    var count = 0;
    void fail() {
      if (mounted && mark == generation) {
        stop();
        setState(() => unavailable = true);
      }
    }

    try {
      final MagnetometerPort port = mock
          ? DemoMagnetometer()
          : DeviceMagnetometer();
      subscription = port
          .samples()
          .timeout(const Duration(seconds: 3))
          .listen(
            (e) {
              if (!mounted || mark != generation) return;
              setState(() {
                field = e;
                count++;
                if (watch.elapsedMilliseconds >= 1000) {
                  hz = count * 1000 / watch.elapsedMilliseconds;
                  count = 0;
                  watch.reset();
                }
                if (!e.x.isFinite ||
                    !e.y.isFinite ||
                    !e.z.isFinite ||
                    (e.x == 0 && e.y == 0)) {
                  field = null;
                  angle = null;
                  unavailable = true;
                } else {
                  unavailable = false;
                  angle = angle == null
                      ? heading(e)
                      : smooth(angle!, heading(e));
                }
              });
            },
            onError: (Object error) => fail(),
            onDone: fail,
            cancelOnError: true,
          );
    } catch (_) {
      scheduleMicrotask(fail);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && running) {
      setState(start);
    } else {
      stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = field;
    final c = context.colors;
    final a = running && !unavailable ? angle : null;
    final deg = a == null ? null : a.round() % 360;
    final title = !running
        ? 'Mesure arrêtée'
        : unavailable
        ? 'Capteur indisponible'
        : deg == null
        ? 'Recherche du signal…'
        : '$deg°  ·  ${const ['Nord', 'Nord-est', 'Est', 'Sud-est', 'Sud', 'Sud-ouest', 'Ouest', 'Nord-ouest'][((deg + 22.5) / 45).floor() % 8]}';
    final strength = f == null
        ? null
        : math.sqrt(f.x * f.x + f.y * f.y + f.z * f.z);
    return Scaffold(
      appBar: AppBar(title: Text(diagnostic ? 'Diagnostic' : 'Boussole')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const RadialGradient(
                    radius: .85,
                    colors: [Color(0xff4a2f2a), Color(0xff222222)],
                  ),
                ),
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          mock ? Icons.science_outlined : Icons.sensors,
                          color: const Color(0xffffb3a2),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            mock
                                ? 'Simulation • données fictives'
                                : 'Magnétomètre réel',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        // Simulation réservée au développement : jamais proposée dans l'application livrée.
                        if (kDebugMode) Switch(
                          value: mock,
                          activeTrackColor: const Color(0xffffb3a2),
                          activeThumbColor: const Color(0xff222222),
                          onChanged: (v) => setState(() {
                            mock = v;
                            running = true;
                            start();
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AnimatedSwitcher(
                      duration: motion(context, 340),
                      child: diagnostic
                          ? SizedBox(
                              key: const ValueKey('diag'),
                              height: 234,
                              child: Center(
                                child: Text(
                                  f == null || a == null
                                      ? 'Aucune mesure active'
                                      : 'X   ${f.x.toStringAsFixed(1)} µT\nY   ${f.y.toStringAsFixed(1)} µT\nZ   ${f.z.toStringAsFixed(1)} µT\n${hz.toStringAsFixed(1)} Hz',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    height: 1.8,
                                  ),
                                ),
                              ),
                            )
                          : SizedBox.square(
                              dimension: 234,
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: 1),
                                duration: motion(context, 600),
                                curve: Curves.easeOutCubic,
                                builder: (_, t, _) => Transform.scale(
                                  scale: .85 + .15 * t,
                                  child: CustomPaint(painter: _Dial(a)),
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      a == null
                          ? (running && !mock
                                ? 'Aucune mesure reçue du magnétomètre de ce téléphone.'
                                : 'Aucune mesure active')
                          : 'Champ magnétique  ·  ${strength!.toStringAsFixed(1)} µT',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xffffd9cf),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => diagnostic = !diagnostic),
                      child: Text(
                        diagnostic ? 'Retour boussole' : 'Diagnostic',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => setState(() {
                        running = !running || unavailable;
                        if (running) {
                          start();
                        } else {
                          stop();
                        }
                      }),
                      icon: Icon(
                        running && !unavailable
                            ? Icons.pause
                            : Icons.play_arrow,
                      ),
                      label: Text(
                        running && !unavailable ? 'Arrêter' : 'Tester',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.screen_rotation_outlined, color: c.action),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Gardez le téléphone à plat, loin du métal. Cap magnétique indicatif uniquement, sans compensation d’inclinaison.',
                        style: TextStyle(color: c.inkSoft, fontSize: 13),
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

class _Dial extends CustomPainter {
  const _Dial(this.angle);
  final double? angle;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(r / 117);
    final p = Paint()..color = const Color(0xff1a1716);
    canvas.drawCircle(Offset.zero, 115, p);
    canvas.drawCircle(
      Offset.zero,
      114,
      p
        ..style = PaintingStyle.stroke
        ..color = const Color(0xff8a6258)
        ..strokeWidth = 1.5,
    );
    canvas.drawCircle(Offset.zero, 67, p..color = const Color(0xff4a3530));
    final a = -(angle ?? 0) * math.pi / 180;
    canvas.save();
    canvas.rotate(a);
    for (int i = 0; i < 72; i++) {
      final major = i % 9 == 0;
      canvas.drawLine(
        const Offset(0, -107),
        Offset(0, major ? -94 : -101),
        p
          ..strokeWidth = major ? 2.5 : 1
          ..color = major ? const Color(0xffffc7b8) : const Color(0xff80706b),
      );
      if (major) {
        final text = TextPainter(
          text: TextSpan(
            text: const ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'][i ~/ 9],
            style: TextStyle(
              color: i == 0 ? const Color(0xffef533b) : Colors.white,
              fontSize: i % 18 == 0 ? 16 : 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        canvas.save();
        canvas.translate(0, -81);
        canvas.rotate(-a - i * math.pi / 36);
        text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
        canvas.restore();
        text.dispose();
      }
      canvas.rotate(math.pi / 36);
    }
    if (angle != null) {
      for (final color in const [Color(0xffef533b), Color(0xffffb3a2)]) {
        canvas.drawPath(
          Path()
            ..moveTo(0, -62)
            ..lineTo(12, 0)
            ..lineTo(-12, 0)
            ..close(),
          p
            ..style = PaintingStyle.fill
            ..color = color,
        );
        canvas.rotate(math.pi);
      }
      canvas.drawCircle(Offset.zero, 8, p..color = Colors.white);
      canvas.drawCircle(Offset.zero, 5, p..color = const Color(0xff1a1716));
    }
    canvas.restore();
    if (angle == null) {
      canvas.drawLine(
        const Offset(-14, 0),
        const Offset(14, 0),
        p
          ..color = Colors.white
          ..strokeWidth = 3,
      );
    } else {
      canvas.drawPath(
        Path()
          ..moveTo(-7, -117)
          ..lineTo(7, -117)
          ..lineTo(0, -108)
          ..close(),
        p..color = Colors.white,
      );
    }
  }

  @override
  bool shouldRepaint(_Dial old) => angle != old.angle;
}
