import 'dart:math' as math;

typedef Axis3 = ({double x, double y, double z});

/// Rotation de la carte (degrés) après [dt], pour qu'elle reste fixe par rapport au terrain.
///
/// Le gyroscope mesure la vitesse autour des trois axes du téléphone. Seule la part autour de la
/// verticale compte ; la verticale vient de l'accéléromètre, ce qui marche téléphone à plat ou incliné.
double turnMap(double rotation, {required Axis3 gyro, required Axis3 gravity, required Duration dt}) {
  final norm = math.sqrt(gravity.x * gravity.x + gravity.y * gravity.y + gravity.z * gravity.z);
  if (norm < 1) return rotation;
  final aroundVertical = (gyro.x * gravity.x + gyro.y * gravity.y + gyro.z * gravity.z) / norm;
  final next = rotation + aroundVertical * dt.inMicroseconds / 1e6 * 180 / math.pi;
  return (next % 360 + 360) % 360;
}

/// Cap (0–360°) de [from] vers [to], en latitude et longitude.
double bearing(({double lat, double lng}) from, ({double lat, double lng}) to) {
  double rad(double d) => d * math.pi / 180;
  final dLng = rad(to.lng - from.lng);
  final y = math.sin(dLng) * math.cos(rad(to.lat));
  final x =
      math.cos(rad(from.lat)) * math.sin(rad(to.lat)) -
      math.sin(rad(from.lat)) * math.cos(rad(to.lat)) * math.cos(dLng);
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

/// Où se trouve le patient par rapport à la direction visée par le téléphone.
String relativeDirection(double patientBearing, double heading) {
  final delta = (patientBearing - heading + 540) % 360 - 180;
  if (delta.abs() <= 20) return 'Droit devant';
  if (delta.abs() >= 150) return 'Derrière vous';
  return delta > 0 ? 'Sur votre droite' : 'Sur votre gauche';
}
