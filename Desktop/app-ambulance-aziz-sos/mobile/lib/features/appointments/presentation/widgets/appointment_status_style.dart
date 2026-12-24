import 'package:flutter/material.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import '../../domain/entities/appointment_status.dart';

extension AppointmentStatusStyle on AppointmentStatus {
  IconData get icon => switch (this) {
        AppointmentStatus.pending => PhosphorIconsLight.clock,
        AppointmentStatus.confirmed => PhosphorIconsLight.checkCircle,
        AppointmentStatus.rejected => PhosphorIconsLight.xCircle,
        AppointmentStatus.cancelled => PhosphorIconsLight.x,
        AppointmentStatus.completed => PhosphorIconsLight.calendarCheck,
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
