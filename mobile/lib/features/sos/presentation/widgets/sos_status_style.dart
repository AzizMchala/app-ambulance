import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../core/theme/status_pill.dart';
import '../../domain/entities/sos_location.dart';
import '../../domain/entities/sos_status.dart';

/// Traduction visuelle d'un statut : libellé, phrase de titre, tonalité et icône.
extension SosStatusStyle on SosStatus {
  String label(AppLocalizations l) => switch (this) {
    SosStatus.pending => l.statusPending,
    SosStatus.accepted => l.statusAccepted,
    SosStatus.inProgress => l.statusInProgress,
    SosStatus.completed => l.statusCompleted,
    SosStatus.rejected => l.statusRejected,
    SosStatus.cancelled => l.statusCancelled,
    SosStatus.unknown => l.statusUnknown,
  };

  String headline(AppLocalizations l) => switch (this) {
    SosStatus.pending => l.statusHeadlinePending,
    SosStatus.accepted => l.statusHeadlineAccepted,
    SosStatus.inProgress => l.statusHeadlineInProgress,
    SosStatus.completed => l.statusHeadlineCompleted,
    SosStatus.rejected => l.statusHeadlineRejected,
    SosStatus.cancelled => l.statusHeadlineCancelled,
    SosStatus.unknown => l.statusHeadlineUnknown,
  };

  StatusTone get tone => switch (this) {
    SosStatus.pending => StatusTone.warning,
    SosStatus.accepted || SosStatus.inProgress => StatusTone.info,
    SosStatus.completed => StatusTone.success,
    SosStatus.rejected => StatusTone.danger,
    SosStatus.cancelled || SosStatus.unknown => StatusTone.neutral,
  };

  IconData get icon => switch (this) {
    SosStatus.pending => Icons.hourglass_empty_rounded,
    SosStatus.accepted => Icons.check_circle_outline_rounded,
    SosStatus.inProgress => Icons.airport_shuttle_outlined,
    SosStatus.completed => Icons.verified_outlined,
    SosStatus.rejected => Icons.cancel_outlined,
    SosStatus.cancelled => Icons.block_rounded,
    SosStatus.unknown => Icons.help_outline_rounded,
  };
}

extension LocationSourceStyle on LocationSource {
  String label(AppLocalizations l) => switch (this) {
    LocationSource.gps => l.locationSourceGps,
    LocationSource.lastKnown => l.locationSourceLastKnown,
    LocationSource.manual => l.locationSourceManual,
  };

  IconData get icon => switch (this) {
    LocationSource.gps => Icons.my_location_rounded,
    LocationSource.lastKnown => Icons.history_rounded,
    LocationSource.manual => Icons.pin_drop_outlined,
  };
}
