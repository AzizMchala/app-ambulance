import 'package:flutter/material.dart';

import '../../domain/entities/appointment_status.dart';

extension AppointmentStatusStyle on AppointmentStatus {
  IconData get icon => switch (this) {
        AppointmentStatus.pending => Icons.schedule_rounded,
        AppointmentStatus.confirmed => Icons.check_circle_outline_rounded,
        AppointmentStatus.rejected => Icons.cancel_outlined,
        AppointmentStatus.cancelled => Icons.close_rounded,
        AppointmentStatus.completed => Icons.event_available_rounded,
      };

  String get label => switch (this) {
        AppointmentStatus.pending => 'En attente',
        AppointmentStatus.confirmed => 'Confirmé',
        AppointmentStatus.rejected => 'Refusé',
        AppointmentStatus.cancelled => 'Annulé',
        AppointmentStatus.completed => 'Terminé',
      };

  String get headline => switch (this) {
        AppointmentStatus.pending => 'Demande en attente de confirmation',
        AppointmentStatus.confirmed => 'Rendez-vous confirmé par l\'hôpital',
        AppointmentStatus.rejected => 'Demande de rendez-vous refusée',
        AppointmentStatus.cancelled => 'Rendez-vous annulé',
        AppointmentStatus.completed => 'Rendez-vous effectué',
      };
}
