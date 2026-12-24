import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/brand/najd_logo.dart';
import '../../../../core/theme/widgets.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../../auth/presentation/session_controller.dart';

/// Coquille de l'Espace Staff (RESPONDER / PARAMEDIC) réservant proprement
/// l'emplacement des modules E3 (Gestion des ambulances) et E6 (Équipe & Rapport)
/// pour les collègues, sans implémenter leur travail métier.
class StaffShellScreen extends ConsumerStatefulWidget {
  const StaffShellScreen({super.key});

  @override
  ConsumerState<StaffShellScreen> createState() => _StaffShellScreenState();
}

class _StaffShellScreenState extends ConsumerState<StaffShellScreen> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final user = ref.watch(sessionControllerProvider).value;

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
                colors: AppColors.headerGradient(brightness),
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
            ),
            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 12,
              left: 20,
              right: 14,
              bottom: 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (user?.isAdmin == true) ...[
                      IconButton(
                        onPressed: () => context.go('/admin'),
                        icon: Icon(Icons.arrow_back_rounded, color: c.ink),
                        tooltip: 'Retour Admin',
                      ),
                    ],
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
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StatusPill(
                      label: user?.roleLabel ?? 'Staff Médical',
                      tone: StatusTone.info,
                    ),
                    Text(
                      'Bonjour ${user?.firstName ?? ''}',
                      style: context.text.titleMedium!.copyWith(color: c.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Espace Staff NAJD\'ALERTE — Modules terrain réservés',
                  style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                ),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppMotion.normal,
              child: _tabIndex == 0
                  // TODO(E3): Remplacer _ReservedModuleTab par l'écran Gestion des ambulances (E3).
                  ? const _ReservedModuleTab(
                      key: ValueKey('staff-e3'),
                      moduleCode: 'E3',
                      title: 'Gestion des ambulances',
                      subtitle: 'Emplacement réservé au responsable du module E3',
                      icon: Icons.airport_shuttle_rounded,
                      sensorTitle: 'Capteur prévu : Magnétomètre',
                      sensorDescription:
                          "Afficher une boussole ou la direction d'une ambulance sélectionnée sur la carte.",
                      features: [
                        'Ajouter, afficher et modifier les ambulances',
                        'Gérer leur état : libre, affectée ou hors service',
                        'Attribuer un véhicule à un SOS accepté',
                      ],
                      apiEndpoint: '/api/ambulances',
                    )
                  // TODO(E6): Remplacer _ReservedModuleTab par l'écran Équipe et rapport d'ambulance (E6).
                  : const _ReservedModuleTab(
                      key: ValueKey('staff-e6'),
                      moduleCode: 'E6',
                      title: "Équipe et rapport d'ambulance",
                      subtitle: 'Emplacement réservé au responsable du module E6',
                      icon: Icons.groups_rounded,
                      sensorTitle: 'Capteur prévu : Gyroscope',
                      sensorDescription:
                          "Faire pivoter la carte dans la direction où l'équipe oriente le téléphone vers le patient.",
                      features: [
                        'Associer des membres à une ambulance',
                        'Recevoir la mission attribuée et signaler les étapes',
                        "Envoyer le rapport d'intervention à l'hôpital",
                      ],
                      apiEndpoint: '/api/missions',
                    ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.line))),
        child: NavigationBar(
          height: 64,
          backgroundColor: c.surface,
          surfaceTintColor: Colors.transparent,
          indicatorColor: c.actionTint,
          selectedIndex: _tabIndex,
          onDestinationSelected: (idx) {
            NajdHaptics.loginTap();
            setState(() => _tabIndex = idx);
          },
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.airport_shuttle_outlined, color: c.inkMuted),
              selectedIcon: Icon(Icons.airport_shuttle_rounded, color: c.action),
              label: 'Ambulances (E3)',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined, color: c.inkMuted),
              selectedIcon: Icon(Icons.assignment_rounded, color: c.action),
              label: 'Équipe & Rapport (E6)',
            ),
          ],
        ),
      ),
    );
  }
}

class _ReservedModuleTab extends StatelessWidget {
  const _ReservedModuleTab({
    super.key,
    required this.moduleCode,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.sensorTitle,
    required this.sensorDescription,
    required this.features,
    required this.apiEndpoint,
  });

  final String moduleCode;
  final String title;
  final String subtitle;
  final IconData icon;
  final String sensorTitle;
  final String sensorDescription;
  final List<String> features;
  final String apiEndpoint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        ContentFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                color: c.surfaceSunken,
                borderSide: BorderSide(color: c.line),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconBadge(
                          icon: icon,
                          background: c.actionTint,
                          foreground: c.action,
                          size: 48,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              StatusPill(label: 'Module $moduleCode', tone: StatusTone.info),
                              const SizedBox(height: 6),
                              Text(title, style: context.text.titleLarge),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(subtitle, style: context.text.bodyMedium),
                    const SizedBox(height: 14),
                    ...features.map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.check_circle_outline_rounded, size: 18, color: c.action),
                            const SizedBox(width: 8),
                            Expanded(child: Text(f, style: context.text.bodyLarge)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              AppCard(
                color: c.surfaceSunken,
                borderSide: BorderSide(color: c.line),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBadge(
                      icon: Icons.explore_outlined,
                      background: c.actionTint,
                      foreground: c.action,
                      size: 42,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(sensorTitle, style: context.text.titleMedium),
                          const SizedBox(height: 4),
                          Text(sensorDescription, style: context.text.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              InlineNotice(
                tone: NoticeTone.info,
                message: 'Route API protégée prête : $apiEndpoint (accessible uniquement au Staff / Admin, bloqué 403 aux clients).',
              ),
            ],
          ),
        ),
      ],
    );
  }
}
