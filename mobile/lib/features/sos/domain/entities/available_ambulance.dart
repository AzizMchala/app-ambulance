/// Capacité déclarée par l'hôpital. Ce véhicule n'est pas réservé au patient.
class AvailableAmbulance {
  const AvailableAmbulance({
    required this.label,
    this.governorate,
    required this.bodyStyle,
    required this.vehicleType,
    required this.specialties,
    required this.equipment,
  });

  final String label;
  final String? governorate;
  final String bodyStyle;
  final String vehicleType;
  final List<AmbulanceDetail> specialties;
  final List<AmbulanceDetail> equipment;
}

typedef AmbulanceDetail = ({String name, int quantity});
