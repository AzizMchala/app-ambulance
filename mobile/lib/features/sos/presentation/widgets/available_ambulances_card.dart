import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../ambulance_fleet/ambulance_image.dart';
import '../../../ambulance_fleet/repository.dart' show states;
import '../../domain/entities/available_ambulance.dart';
import '../providers/sos_providers.dart';

class AvailableAmbulancesCard extends ConsumerStatefulWidget {
  const AvailableAmbulancesCard({super.key});

  @override
  ConsumerState<AvailableAmbulancesCard> createState() =>
      _AvailableAmbulancesCardState();
}

class _AvailableAmbulancesCardState
    extends ConsumerState<AvailableAmbulancesCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final fleet = ref.watch(availableAmbulancesProvider);
    void refresh() => ref.invalidate(availableAmbulancesProvider);

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x4,
        vertical: AppSpace.x3,
      ),
      child: fleet.when(
        loading: () => Row(
          children: [
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpace.x3),
            Expanded(child: Text(l.ambulanceLoading)),
          ],
        ),
        error: (_, _) => Row(
          children: [
            Expanded(child: Text(l.ambulanceFailed)),
            TextButton(onPressed: refresh, child: Text(l.commonRetry)),
          ],
        ),
        data: (vehicles) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  vehicles.isEmpty
                      ? Icons.info_outline
                      : Icons.check_circle_rounded,
                  color: vehicles.isEmpty ? c.inkSoft : c.success,
                  size: 20,
                ),
                const SizedBox(width: AppSpace.x2),
                Expanded(
                  child: Text(
                    vehicles.isEmpty
                        ? l.ambulanceEmpty
                        : l.ambulanceCount(vehicles.length),
                    style: vehicles.isEmpty
                        ? context.text.bodyMedium
                        : context.text.titleMedium?.copyWith(
                            color: c.success,
                            fontWeight: FontWeight.bold,
                          ),
                  ),
                ),
                IconButton(
                  tooltip: l.ambulanceRefresh,
                  onPressed: fleet.isLoading ? null : refresh,
                  icon: Icon(Icons.refresh_rounded, color: c.action, size: 21),
                ),
              ],
            ),
            if (vehicles.isNotEmpty) ...[
              for (final vehicle
                  in _expanded ? vehicles : vehicles.take(1)) ...[
                const Divider(height: 1),
                _VehicleSummary(vehicle),
              ],
              if (vehicles.length > 1)
                TextButton.icon(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                  label: Text(_expanded ? l.ambulanceLess : l.ambulanceMore),
                ),
              Text(
                l.ambulanceNote,
                style: context.text.bodySmall?.copyWith(color: c.inkSoft),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VehicleSummary extends StatelessWidget {
  const _VehicleSummary(this.vehicle);
  final AvailableAmbulance vehicle;

  String _detail(AmbulanceDetail item) =>
      item.quantity == 1 ? item.name : '${item.quantity} × ${item.name}';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final description = [
      bodyStyles[vehicle.bodyStyle],
      states[vehicle.vehicleType],
    ].whereType<String>().join(' · ');

    Widget line(IconData icon, String title, String content) => Padding(
      padding: const EdgeInsets.only(top: AppSpace.x2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: c.action),
          const SizedBox(width: AppSpace.x2),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: context.text.bodyMedium?.copyWith(color: c.inkSoft),
                children: [
                  TextSpan(
                    text: '$title  ',
                    style: TextStyle(color: c.ink, fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: content),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.x3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AmbulanceImage(thumbnail: true, bodyStyle: vehicle.bodyStyle),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [vehicle.label, ?vehicle.governorate].join(' · '),
                      style: context.text.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      description,
                      style: context.text.bodyMedium?.copyWith(
                        color: c.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          line(
            Icons.groups_outlined,
            l.ambulanceCrew,
            [
              l.ambulanceDriver,
              ...vehicle.specialties.map(_detail),
            ].join(' · '),
          ),
          line(
            Icons.medical_services_outlined,
            l.ambulanceEquipment,
            vehicle.equipment.isEmpty
                ? l.ambulanceEquipmentEmpty
                : vehicle.equipment.map(_detail).join(' · '),
          ),
        ],
      ),
    );
  }
}
