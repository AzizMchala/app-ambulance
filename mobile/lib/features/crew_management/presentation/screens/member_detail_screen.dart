import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/section_card.dart';
import '../providers/crew_provider.dart';

class MemberDetailScreen extends ConsumerWidget {
  final String memberId;

  const MemberDetailScreen({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crewState = ref.watch(crewListNotifierProvider);
    final member = crewState.members.firstWhere(
      (m) => m.id == memberId,
      orElse: () => throw Exception('Membre introuvable'),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil du membre'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Profile Header
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      child: Text(
                        member.firstName.isNotEmpty ? member.firstName[0] : 'M',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      member.fullName,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Chip(
                      avatar: const Icon(Icons.badge_rounded, size: 16),
                      label: Text(member.role.label),
                      backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Information Card
            SectionCard(
              title: 'Coordonnées & Informations',
              icon: Icons.contact_page_rounded,
              child: Column(
                children: [
                  _DetailRow(
                    icon: Icons.phone_rounded,
                    label: 'Téléphone',
                    value: member.phone ?? 'Non renseigné',
                  ),
                  const Divider(),
                  _DetailRow(
                    icon: Icons.email_rounded,
                    label: 'Email professionnel',
                    value: member.email ?? 'Non renseigné',
                  ),
                  const Divider(),
                  _DetailRow(
                    icon: Icons.verified_user_rounded,
                    label: 'Qualifications',
                    value: member.qualification ?? 'Diplôme général d\'urgence',
                  ),
                  const Divider(),
                  _DetailRow(
                    icon: Icons.airport_shuttle_rounded,
                    label: 'Ambulance affectée',
                    value: member.assignedAmbulanceRegistration != null
                        ? 'Véhicule ${member.assignedAmbulanceRegistration}'
                        : 'Aucune affectation active',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
