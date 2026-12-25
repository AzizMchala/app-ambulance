import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/map_tiles.dart';
import '../../../core/theme/widgets.dart';
import '../../ambulance_fleet/compass.dart' show heading;
import '../../ambulance_fleet/repository.dart';
import '../domain/map_orientation.dart';

/// Carte vers le patient (E6) : elle pivote avec le téléphone grâce au gyroscope.
///
/// Le magnétomètre donne le nord une seule fois, à l'ouverture ou au recalage ; le gyroscope suit
/// ensuite le mouvement sans être perturbé par la carrosserie de l'ambulance.
class PatientMapScreen extends ConsumerStatefulWidget {
  const PatientMapScreen({super.key, required this.missionId});

  final int missionId;

  @override
  ConsumerState<PatientMapScreen> createState() => _PatientMapScreenState();
}

class _PatientMapScreenState extends ConsumerState<PatientMapScreen> with WidgetsBindingObserver {
  final _map = MapController();
  final _subscriptions = <StreamSubscription<Object?>>[];
  StreamSubscription<MagnetometerEvent>? _north;
  Axis3 _gravity = (x: 0, y: 0, z: 0);
  DateTime? _lastTurn;
  double _rotation = 0;
  bool _mapReady = false;
  bool _gyroscope = false;
  bool _oriented = false;
  bool _sensorsFailed = false;
  GeoFix? _team;
  AppFailure? _locationFailure;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
    _locate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stop();
    _map.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _listen();
    } else {
      _stop();
    }
  }

  void _stop() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    _north?.cancel();
    _north = null;
    _lastTurn = null;
  }

  void _listen() {
    _stop();
    void failed(Object _) {
      if (mounted) setState(() => _sensorsFailed = true);
    }

    _subscriptions
      ..add(
        accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
          // Filtre passe-bas : ne garder que la pesanteur, pas les secousses de la route.
          final empty = _gravity == (x: 0.0, y: 0.0, z: 0.0);
          double mix(double old, double now) => empty ? now : old * .85 + now * .15;
          _gravity = (x: mix(_gravity.x, e.x), y: mix(_gravity.y, e.y), z: mix(_gravity.z, e.z));
        }, onError: failed),
      )
      ..add(gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval).listen(_onTurn, onError: failed));
    _findNorth();
  }

  void _findNorth() {
    _north?.cancel();
    _north = magnetometerEventStream().listen((e) {
      if (e.x == 0 && e.y == 0) return;
      _north?.cancel();
      _north = null;
      _rotate(360 - heading((x: e.x, y: e.y, z: e.z)));
      setState(() => _oriented = true);
    }, onError: (Object _) {});
  }

  void _onTurn(GyroscopeEvent e) {
    final now = DateTime.now();
    final last = _lastTurn;
    _lastTurn = now;
    if (!_gyroscope) setState(() => _gyroscope = true);
    if (last == null) return;
    _rotate(turnMap(_rotation, gyro: (x: e.x, y: e.y, z: e.z), gravity: _gravity, dt: now.difference(last)));
  }

  void _rotate(double next) {
    final moved = (next - _rotation).abs() > .05;
    _rotation = next;
    if (_mapReady && moved) _map.rotate(next);
  }

  Future<void> _locate() async {
    final service = ref.read(locationServiceProvider);
    try {
      if (await service.checkPermission() == LocationPermissionStatus.denied) await service.requestPermission();
      final fix = await service.currentFix(timeout: const Duration(seconds: 15));
      if (mounted) {
        setState(() {
          _team = fix;
          _locationFailure = null;
        });
      }
    } on AppFailure catch (f) {
      if (mounted) setState(() => _locationFailure = f);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fleet = ref.watch(fleetData);
    final mission = fleet.value?.rows('missions').where((m) => m['id'] == widget.missionId).firstOrNull;
    final lat = (mission?['latitude'] as num?)?.toDouble();
    final lng = (mission?['longitude'] as num?)?.toDouble();

    return Scaffold(
      appBar: AppBar(title: const Text('Vers le patient')),
      body: fleet.isLoading && !fleet.hasValue
          ? const LoadingView()
          : fleet.hasError && !fleet.hasValue
          ? ErrorView(message: problem(fleet.error!), onRetry: () => ref.invalidate(fleetData))
          : lat == null || lng == null
          ? MessageView(
              icon: Icons.location_off_outlined,
              title: 'Pas de position GPS',
              body: mission?['address'] as String? ?? 'Cette mission n’est plus active ou n’a pas de coordonnées.',
            )
          : _buildMap(context, LatLng(lat, lng), mission!['address'] as String?),
    );
  }

  Widget _buildMap(BuildContext context, LatLng patient, String? address) {
    final c = context.colors;
    final fix = _team;
    final team = fix == null ? null : LatLng(fix.latitude, fix.longitude);
    final distance = team == null ? null : const Distance().as(LengthUnit.Meter, team, patient);

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: patient,
            initialZoom: 16,
            initialRotation: _rotation,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            onMapReady: () {
              _mapReady = true;
              _map.rotate(_rotation);
            },
          ),
          children: [
            TileLayer(urlTemplate: MapTiles.urlTemplate, userAgentPackageName: MapTiles.userAgentPackageName),
            if (team != null)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: [team, patient],
                    color: c.action,
                    strokeWidth: 4,
                    pattern: StrokePattern.dashed(segments: const [12, 8]),
                  ),
                ],
              ),
            MarkerLayer(
              rotate: true,
              markers: [
                if (team != null)
                  Marker(
                    point: team,
                    width: 40,
                    height: 40,
                    child: _Pin(icon: Icons.airport_shuttle_rounded, color: c.ink, foreground: c.canvas),
                  ),
                Marker(
                  point: patient,
                  width: 48,
                  height: 48,
                  child: _Pin(icon: Icons.person_rounded, color: c.action, foreground: c.onAction),
                ),
              ],
            ),
            SimpleAttributionWidget(source: Text(MapTiles.attribution)),
          ],
        ),
        Positioned(
          left: 16,
          right: 16,
          top: 16,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (team != null && _oriented)
                  StreamBuilder<void>(
                    stream: Stream<void>.periodic(const Duration(milliseconds: 250)),
                    builder: (_, _) => Text(
                      relativeDirection(
                        bearing(
                          (lat: team.latitude, lng: team.longitude),
                          (lat: patient.latitude, lng: patient.longitude),
                        ),
                        (360 - _rotation) % 360,
                      ),
                      style: context.text.headlineSmall,
                    ),
                  )
                else
                  Text(address ?? 'Position du patient', style: context.text.titleLarge),
                if (distance != null)
                  Text(
                    distance < 1000
                        ? 'Patient à ${distance.round()} m à vol d’oiseau'
                        : 'Patient à ${(distance / 1000).toStringAsFixed(1).replaceAll('.', ',')} km à vol d’oiseau',
                    style: context.text.bodyMedium,
                  )
                else if (_locationFailure != null)
                  TextButton(onPressed: _locate, child: const Text('Position de l’équipe indisponible. Réessayer')),
                if (!_gyroscope && _sensorsFailed)
                  Text('Ce téléphone n’a pas de gyroscope : la carte reste fixe.', style: context.text.bodySmall),
              ],
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 28,
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Recentrer',
                  icon: Icons.my_location_rounded,
                  variant: AppButtonVariant.secondary,
                  onPressed: () {
                    _locate();
                    if (team == null) {
                      _map.move(patient, 16);
                    } else {
                      _map.fitCamera(
                        CameraFit.coordinates(
                          coordinates: [team, patient],
                          padding: const EdgeInsets.fromLTRB(60, 170, 60, 120),
                          maxZoom: 17,
                        ),
                      );
                    }
                  },
                ),
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: AppButton(label: 'Recaler le nord', icon: Icons.explore_outlined, onPressed: _findNorth),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Pin extends StatelessWidget {
  const _Pin({required this.icon, required this.color, required this.foreground});

  final IconData icon;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: foreground, width: 3),
      boxShadow: context.colors.shadowFloat,
    ),
    child: Icon(icon, color: foreground, size: 22),
  );
}
