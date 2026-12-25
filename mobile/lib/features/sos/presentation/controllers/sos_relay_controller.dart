import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/utils/request_id.dart';
import '../../domain/entities/sos_request.dart';
import '../../domain/usecases/build_sos_draft.dart';
import '../../domain/usecases/get_sos_location.dart';
import '../providers/sos_providers.dart';
import 'sos_history_controller.dart';

sealed class SosRelayState {
  const SosRelayState();
}

class RelayIdle extends SosRelayState {
  const RelayIdle();
}

class RelayLocating extends SosRelayState {
  const RelayLocating();
}

class RelaySending extends SosRelayState {
  const RelaySending();
}

/// Seule une position ancienne est disponible : le patient décide de l'envoyer ou non.
class RelayStalePosition extends SosRelayState {
  const RelayStalePosition(this.reading);

  final SosLocationReading reading;
}

/// Enregistrement confirmé par le serveur.
class RelayReceived extends SosRelayState {
  const RelayReceived(this.request);

  final SosRequest request;
}

class RelayFailed extends SosRelayState {
  const RelayFailed(this.failure);

  final AppFailure failure;
}

/// Transmet à l'hôpital l'alerte déclenchée par le maintien de 5 secondes.
///
/// Le provider n'est pas `autoDispose` : fermer la fiche d'alerte n'interrompt pas l'envoi.
/// Une même alerte garde sa clé d'idempotence, un nouvel essai ne crée jamais de doublon.
class SosRelayController extends Notifier<SosRelayState> {
  String _requestId = '';

  @override
  SosRelayState build() => const RelayIdle();

  bool get _busy => state is RelayLocating || state is RelaySending;

  /// Nouvelle alerte.
  Future<void> start() async {
    if (_busy) return;
    _requestId = newRequestId();
    await retry();
  }

  Future<void> retry() async {
    if (_busy) return;
    state = const RelayLocating();
    try {
      final location = ref.read(locationServiceProvider);
      if (await location.checkPermission() == LocationPermissionStatus.denied) await location.requestPermission();
      final reading = await ref.read(getSosLocationProvider)();
      if (reading.isStale) {
        state = RelayStalePosition(reading);
      } else {
        await _send(reading);
      }
    } on AppFailure catch (f) {
      state = RelayFailed(f);
    } catch (e) {
      state = RelayFailed(UnexpectedFailure(e));
    }
  }

  Future<void> sendStale(SosLocationReading reading) => _send(reading, acceptStale: true);

  Future<void> _send(SosLocationReading reading, {bool acceptStale = false}) async {
    state = const RelaySending();
    try {
      final result = ref.read(buildSosDraftProvider)(
        clientRequestId: _requestId,
        reading: reading,
        acceptStale: acceptStale,
        address: '',
      );
      final request = await ref.read(sendSosProvider)((result as SosDraftReady).draft);
      ref.invalidate(latestSosProvider);
      ref.invalidate(sosHistoryControllerProvider);
      state = RelayReceived(request);
    } on AppFailure catch (f) {
      state = RelayFailed(f);
    } catch (e) {
      state = RelayFailed(UnexpectedFailure(e));
    }
  }
}

final sosRelayControllerProvider = NotifierProvider<SosRelayController, SosRelayState>(SosRelayController.new);
