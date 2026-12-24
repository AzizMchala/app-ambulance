import '../../../../shared/widgets/status_pill.dart';

/// Statuts possibles d'un rendez-vous hospitalier.
enum AppointmentStatus {
  pending('PENDING'),
  confirmed('CONFIRMED'),
  rejected('REJECTED'),
  cancelled('CANCELLED'),
  completed('COMPLETED');

  const AppointmentStatus(this.jsonValue);

  final String jsonValue;

  static AppointmentStatus fromJson(String value) {
    return AppointmentStatus.values.firstWhere(
      (s) => s.jsonValue.toUpperCase() == value.toUpperCase(),
      orElse: () => AppointmentStatus.pending,
    );
  }

  /// Tonalité visuelle pour [StatusPill].
  StatusTone get tone => switch (this) {
        AppointmentStatus.pending => StatusTone.warning,
        AppointmentStatus.confirmed => StatusTone.success,
        AppointmentStatus.rejected => StatusTone.danger,
        AppointmentStatus.cancelled => StatusTone.neutral,
        AppointmentStatus.completed => StatusTone.info,
      };

  /// Un rendez-vous est modifiable seulement s'il est en attente.
  bool get isEditable => this == AppointmentStatus.pending;

  /// Un rendez-vous peut être annulé s'il est en attente ou confirmé.
  bool get isCancellable =>
      this == AppointmentStatus.pending || this == AppointmentStatus.confirmed;

  /// Indique si le rendez-vous a atteint un statut final.
  bool get isTerminal =>
      this == AppointmentStatus.rejected ||
      this == AppointmentStatus.cancelled ||
      this == AppointmentStatus.completed;
}
