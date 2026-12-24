import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/brand/najd_transitions.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../triage/data/triage_repository.dart';
import '../../../triage/domain/voice_triage_result.dart';
import '../../../triage/presentation/voice_triage_screen.dart';

/// Onglet « Historique » : liste des alertes SOS et fiches de triage vocal IA.
class EmergencyHistoryTab extends ConsumerStatefulWidget {
  const EmergencyHistoryTab({super.key});

  @override
  ConsumerState<EmergencyHistoryTab> createState() => _EmergencyHistoryTabState();
}

class _EmergencyHistoryTabState extends ConsumerState<EmergencyHistoryTab> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(_refresh);
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _loading = true);
    final remote = await ref.read(triageRepositoryProvider).listHistory();
    if (!mounted) return;
    if (remote.isNotEmpty) {
      ref.read(triageHistoryProvider.notifier).mergeRemote(remote);
    }
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final items = ref.watch(triageHistoryProvider);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppColors.headerGradient(brightness),
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(color: c.action, shape: BoxShape.circle),
                        child: const Icon(Icons.history_rounded, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Historique des urgences',
                              style: context.text.titleLarge!.copyWith(color: c.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Fiches de triage vocal IA et appels SAMU envoyés.',
                              style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.x4),
                AppButton(
                  label: 'Nouveau triage vocal IA',
                  icon: Icons.mic_rounded,
                  onPressed: () {
                    NajdHaptics.loginTap();
                    Navigator.of(context).push(
                      buildNajdFadeSlideRoute<void>(builder: (_) => const VoiceTriageScreen()),
                    );
                  },
                ),
                const SizedBox(height: AppSpace.x5),
                if (_loading && items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (items.isEmpty)
                  AppCard(
                    color: c.surfaceSunken,
                    child: Column(
                      children: [
                        IconBadge(
                          icon: Icons.medical_information_outlined,
                          background: c.actionTint,
                          foreground: c.action,
                          size: 52,
                        ),
                        const SizedBox(height: AppSpace.x3),
                        Text('Aucune alerte enregistrée', style: context.text.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'Vos fiches de triage vocal IA apparaîtront ici dès votre première dictée.',
                          textAlign: TextAlign.center,
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  )
                else
                  ...items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _HistoryCard(item: item),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.item});

  final VoiceTriageResult item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final tone = switch (item.severity) {
      TriageSeverity.p0Vital => StatusTone.danger,
      TriageSeverity.p1Urgent => StatusTone.warning,
      TriageSeverity.p2Moderate => StatusTone.success,
    };

    return AppCard(
      color: c.surfaceSunken,
      borderSide: BorderSide(color: c.line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusPill(label: item.severityLabel, tone: tone),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  Formatters.relative(l, item.dispatchedAt),
                  textAlign: TextAlign.end,
                  style: context.text.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            item.suspectedCondition,
            style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '« ${item.transcript} »',
            style: context.text.bodySmall!.copyWith(fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.location_on_outlined, size: 15, color: c.action),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  item.location,
                  style: context.text.bodySmall!.copyWith(color: c.ink),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(Icons.airport_shuttle_outlined, size: 15, color: c.action),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${item.dispatchUnit} (~${item.etaMinutes} min)',
                  style: context.text.bodySmall!.copyWith(color: c.action, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
