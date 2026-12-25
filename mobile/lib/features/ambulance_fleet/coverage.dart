import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'regions.dart';
import 'repository.dart';

const _sea = Color(0xfffff6f3);
const _ink = Color(0xff222222);
const _accent = Color(0xff14724f);
const _blue = Color(0xffc93b25);
const _empty = Color(0xff8a5a00);

/// Indicateur de rattachement, sans extrapoler une position GPS.
bool ready(Item v) =>
    v['status'] == 'AVAILABLE' && v['paramedic_user_id'] != null;

Map<String, int> coverage(Iterable<Item> vehicles) {
  final counts = {for (final name in governorates) name: 0};
  for (final v in vehicles.where(ready)) {
    final name = v['governorate'];
    if (name is String && counts.containsKey(name)) {
      counts[name] = counts[name]! + 1;
    }
  }
  return counts;
}

class _Area {
  _Area(this.center, this.path);
  final Offset center;
  final Path path;
}

Offset _offset(dynamic pair) =>
    Offset((pair[0] as num).toDouble(), (pair[1] as num).toDouble());

Map<String, _Area>? _cachedAreas;

Future<void> preloadTunisiaMap() async {
  await _load();
}

Future<Map<String, _Area>> _load() async {
  if (_cachedAreas != null) return _cachedAreas!;
  final geo =
      jsonDecode(await rootBundle.loadString('assets/maps/tunisia.json'))
          as Item;
  final areas = <String, _Area>{};
  for (final name in governorates) {
    final values = geo[name] as Item;
    final path = Path();
    for (final ring in values['rings'] as List<dynamic>) {
      path.addPolygon((ring as List<dynamic>).map(_offset).toList(), true);
    }
    areas[name] = _Area(_offset(values['point']), path);
  }
  return _cachedAreas = areas;
}

// Les étiquettes en marge permettent de distinguer les quatre gouvernorats du Grand Tunis.
const _left = <String, double>{
  'Bizerte': 26,
  'Manouba': 56,
  'Jendouba': 86,
  'Béja': 116,
  'Le Kef': 146,
  'Siliana': 176,
  'Kasserine': 206,
  'Sidi Bouzid': 236,
  'Gafsa': 266,
  'Tozeur': 296,
  'Kébili': 339,
  'Tataouine': 407,
};
const _right = <String, double>{
  'Ariana': 26,
  'Tunis': 56,
  'Nabeul': 86,
  'Ben Arous': 116,
  'Zaghouan': 146,
  'Sousse': 176,
  'Monastir': 206,
  'Mahdia': 236,
  'Kairouan': 266,
  'Sfax': 296,
  'Gabès': 339,
  'Médenine': 382,
};
const _size = Size(480, 514);

class _Atlas extends CustomPainter {
  _Atlas(this.areas, this.counts, this.selected);
  final Map<String, _Area> areas;
  final Map<String, int> counts;
  final String? selected;
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0xfff6e3dd)
      ..strokeWidth = .65;
    for (double x = 0; x < size.width; x += 30) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (double y = 0; y < size.height; y += 30) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final fill = Paint();
    for (final entry in areas.entries) {
      final name = entry.key;
      fill.color = selected == name
          ? _blue
          : counts[name] == 0
          ? const Color(0xfff8edd8)
          : const Color(0xffffb3a2);
      canvas.drawPath(entry.value.path, fill);
      canvas.drawPath(
        entry.value.path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = Colors.white,
      );
    }
    for (final side in [_left, _right]) {
      final left = identical(side, _left);
      for (final e in side.entries) {
        final center = areas[e.key]!.center;
        final focus = e.key == selected;
        final color = focus
            ? _blue
            : counts[e.key] == 0
            ? _empty
            : _accent;
        final end = Offset(left ? 116 : 364, e.value);
        final elbow = Offset(left ? 128 : 352, e.value);
        canvas.drawPath(
          Path()
            ..moveTo(end.dx, end.dy)
            ..lineTo(elbow.dx, elbow.dy)
            ..lineTo(center.dx, center.dy),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = focus ? _ink : const Color(0x88806a64)
            ..strokeWidth = focus ? 2 : 0.85,
        );
        canvas.drawCircle(center, focus ? 6 : 4, Paint()..color = Colors.white);
        canvas.drawCircle(center, focus ? 4.5 : 3, Paint()..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_Atlas old) =>
      old.counts != counts || old.selected != selected || old.areas != areas;
}

class TunisiaMap extends StatefulWidget {
  const TunisiaMap({
    required this.counts,
    required this.selected,
    required this.onSelect,
    super.key,
  });
  final Map<String, int> counts;
  final String? selected;
  final ValueChanged<String?> onSelect;
  @override
  State<TunisiaMap> createState() => _MapState();
}

class _MapState extends State<TunisiaMap> {
  late Future<Map<String, _Area>> atlas = _load();
  final transform = TransformationController();
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  void zoom(double factor) {
    final old = transform.value.getMaxScaleOnAxis();
    final scale = (old * factor).clamp(1.0, 3.0);
    final center = transform.toScene(_size.center(Offset.zero));
    transform.value = Matrix4.identity()
      ..translateByDouble(_size.width / 2, _size.height / 2, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-center.dx, -center.dy, 0, 1);
    if (scale == 1) transform.value = Matrix4.identity();
  }

  void select(String region) =>
      widget.onSelect(widget.selected == region ? null : region);

  Widget label(String region, bool left) {
    final active = widget.selected == region;
    final count = widget.counts[region]!;
    final badge = Container(
      width: 21,
      height: 21,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active
            ? Colors.white
            : count > 0
            ? _accent
            : _empty,
      ),
      child: Text(
        '$count',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: active ? _blue : Colors.white,
        ),
      ),
    );
    return Material(
      color: active ? _blue : Colors.white.withValues(alpha: .92),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: () => select(region),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              if (!left) badge,
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      region,
                      style: TextStyle(
                        color: active ? Colors.white : _ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              if (left) badge,
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: _sea,
    child: AspectRatio(
      aspectRatio: _size.aspectRatio,
      child: FutureBuilder<Map<String, _Area>>(
        future: atlas,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => atlas = _load()),
                child: const Text('Recharger la carte'),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final areas = snapshot.data!;
          return FittedBox(
            child: SizedBox.fromSize(
              size: _size,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: InteractiveViewer(
                      transformationController: transform,
                      minScale: 1,
                      maxScale: 3,
                      child: GestureDetector(
                        onTapUp: (event) {
                          for (final entry in areas.entries) {
                            if (entry.value.path.contains(
                              event.localPosition,
                            )) {
                              select(entry.key);
                              return;
                            }
                          }
                          widget.onSelect(null);
                        },
                        child: CustomPaint(
                          painter: _Atlas(
                            areas,
                            widget.counts,
                            widget.selected,
                          ),
                          child: Stack(
                            children: [
                              for (final e in _left.entries)
                                Positioned(
                                  left: 7,
                                  top: e.value - 13,
                                  width: 110,
                                  height: 26,
                                  child: label(e.key, true),
                                ),
                              for (final e in _right.entries)
                                Positioned(
                                  right: 7,
                                  top: e.value - 13,
                                  width: 110,
                                  height: 26,
                                  child: label(e.key, false),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Agrandir',
                            onPressed: () => zoom(1.35),
                            icon: const Icon(Icons.add, color: _ink),
                          ),
                          IconButton(
                            tooltip: 'Réduire',
                            onPressed: () => zoom(1 / 1.35),
                            icon: const Icon(Icons.remove, color: _ink),
                          ),
                          IconButton(
                            tooltip: 'Recentrer',
                            onPressed: () {
                              transform.value = Matrix4.identity();
                              widget.onSelect(null);
                            },
                            icon: const Icon(
                              Icons.center_focus_strong,
                              color: _ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 8,
                    bottom: 5,
                    child: TextButton(
                      onPressed: () => launchUrl(
                        Uri.parse('https://www.openstreetmap.org/copyright'),
                      ),
                      child: const Text(
                        '© OpenStreetMap • geoBoundaries',
                        style: TextStyle(fontSize: 11, color: _ink),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}
