import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/brand/najd_logo.dart';
import '../../../../core/theme/widgets.dart';
import '../../../ambulance_fleet/fleet_screen.dart';
import '../../../appointments/presentation/screens/hospital_new_requests_screen.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../../crew_management/presentation/crew_and_reports_tab.dart';
import '../../../sos_hospital/presentation/screens/hospital_queue_screen.dart';

/// Espace Staff.
///
/// L'hôpital (RESPONDER, ADMIN) traite les SOS (E2), le parc (E3) et les rendez-vous (E4).
/// L'équipe ambulance (PARAMEDIC) ne voit que son véhicule (E3) et ses rapports (E6).
class StaffShellScreen extends ConsumerStatefulWidget {
  const StaffShellScreen({super.key, this.tab});

  /// Onglet demandé par un lien interne (`/staff?tab=sos`).
  final String? tab;

  @override
  ConsumerState<StaffShellScreen> createState() => _StaffShellScreenState();
}

typedef _StaffTab = ({String id, String label, IconData icon, IconData selectedIcon, Widget body});

class _StaffShellScreenState extends ConsumerState<StaffShellScreen> {
  late String? _tab = widget.tab;

  @override
  void didUpdateWidget(StaffShellScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tab != null) _tab = widget.tab;
  }

  static List<_StaffTab> _tabs({required bool paramedic}) => [
    if (!paramedic)
      (
        id: 'sos',
        label: 'SOS',
        icon: Icons.emergency_outlined,
        selectedIcon: Icons.emergency_rounded,
        body: const HospitalQueueScreen(embedded: true),
      ),
    (
      id: 'fleet',
      label: paramedic ? 'Mon ambulance' : 'Ambulances',
      icon: Icons.airport_shuttle_outlined,
      selectedIcon: Icons.airport_shuttle_rounded,
      body: FleetScreen(paramedic ? 'home' : 'list', null, embedded: true),
    ),
    if (!paramedic)
      (
        id: 'appointments',
        label: 'Rendez-vous',
        icon: Icons.calendar_month_outlined,
        selectedIcon: Icons.calendar_month_rounded,
        body: const HospitalNewRequestsScreen(embedded: true),
      ),
    (
      id: 'crew',
      label: paramedic ? 'Équipe et rapports' : 'Rapports',
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
      body: const CrewAndReportsTab(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = ref.watch(sessionControllerProvider).value;
    final tabs = _tabs(paramedic: user?.isParamedic ?? false);
    final found = tabs.indexWhere((t) => t.id == _tab);
    final index = found < 0 ? 0 : found;

    return Scaffold(
      backgroundColor: c.canvas,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.headerGradient(Theme.of(context).brightness),
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 12, left: 20, right: 14, bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (user?.isAdmin == true)
                      IconButton(
                        onPressed: () => context.go('/admin'),
                        icon: Icon(Icons.arrow_back_rounded, color: c.ink),
                        tooltip: 'Retour Admin',
                      ),
                    const Expanded(
                      child: NajdAlerteLogo(
                        variant: NajdLogoVariant.horizontal,
                        markSize: 30,
                        showTagline: false,
                      ),
                    ),
                    const ThemeToggleButton(onPeachHeader: true),
                    const SizedBox(width: 4),
                    const AccountMenuButton(),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Bonjour ${user?.firstName ?? ''}',
                      style: context.text.titleMedium!.copyWith(color: c.ink),
                    ),
                    StatusPill(label: user?.roleLabel ?? 'Staff Médical', tone: StatusTone.info),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            // L'en-tête occupe déjà la barre d'état : les écrans intégrés ne la réservent pas à nouveau.
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: AnimatedSwitcher(
                duration: AppMotion.normal,
                child: KeyedSubtree(key: ValueKey('staff-${tabs[index].id}'), child: tabs[index].body),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.line)),
        ),
        child: NavigationBar(
          height: 64,
          backgroundColor: c.surface,
          surfaceTintColor: Colors.transparent,
          indicatorColor: c.actionTint,
          selectedIndex: index,
          onDestinationSelected: (i) {
            NajdHaptics.loginTap();
            setState(() => _tab = tabs[i].id);
          },
          destinations: [
            for (final t in tabs)
              NavigationDestination(
                icon: Icon(t.icon, color: c.inkMuted),
                selectedIcon: Icon(t.selectedIcon, color: c.action),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}
