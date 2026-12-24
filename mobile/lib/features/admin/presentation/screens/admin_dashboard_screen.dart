import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/brand/najd_logo.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../../staff/presentation/staff_paths.dart';
import '../../data/admin_repository.dart';
import '../../domain/staff_member.dart';

/// Espace Administrateur NAJD'ALERTE : création et gestion des comptes employés (Staff).
class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  Future<void> _openCreateStaffSheet(BuildContext context, WidgetRef ref) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _CreateStaffSheet(),
    );
    if (saved == true && context.mounted) {
      AppFeedback.toast(context, 'Compte employé créé avec succès.');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final brightness = Theme.of(context).brightness;
    final staffAsync = ref.watch(staffDirectoryProvider);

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
                const Row(
                  children: [
                    Expanded(
                      child: NajdAlerteLogo(
                        variant: NajdLogoVariant.horizontal,
                        markSize: 30,
                        showTagline: false,
                      ),
                    ),
                    ThemeToggleButton(onPeachHeader: true),
                    SizedBox(width: 4),
                    AccountMenuButton(),
                  ],
                ),
                const SizedBox(height: 12),
                const StatusPill(label: 'Administrateur', tone: StatusTone.info),
                const SizedBox(height: 6),
                Text(
                  'Gestion du Staff médical',
                  style: context.text.headlineMedium!.copyWith(color: c.ink, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Créez et gérez les comptes des équipes ambulancières et régulateurs.',
                  style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (staffAsync) {
              AsyncError(:final error) when !staffAsync.hasValue => ErrorView(
                message: failureMessage(l, error is AppFailure ? error : UnexpectedFailure(error)),
                onRetry: () => ref.read(staffDirectoryProvider.notifier).refresh(),
              ),
              _ when !staffAsync.hasValue => const LoadingView(),
              AsyncData(:final value) => RefreshIndicator(
                onRefresh: () => ref.read(staffDirectoryProvider.notifier).refresh(),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    ContentFrame(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _StatTile(
                                  label: 'Employés Staff',
                                  value: '${value.length}',
                                  icon: Icons.badge_outlined,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _StatTile(
                                  label: 'Comptes actifs',
                                  value: '${value.where((e) => e.isActive).length}',
                                  icon: Icons.verified_user_outlined,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          AppButton(
                            label: 'Créer un compte employé',
                            icon: Icons.person_add_alt_1_rounded,
                            onPressed: () {
                              NajdHaptics.loginTap();
                              _openCreateStaffSheet(context, ref);
                            },
                          ),
                          const SizedBox(height: 10),
                          AppButton(
                            label: 'Aperçu espace Staff (E3 / E6)',
                            variant: AppButtonVariant.secondary,
                            icon: Icons.airport_shuttle_outlined,
                            onPressed: () => context.go(StaffPaths.home),
                          ),
                          const SizedBox(height: 20),
                          const SectionLabel('Comptes employés enregistrés'),
                          if (value.isEmpty)
                            AppCard(
                              color: c.surfaceSunken,
                              child: Column(
                                children: [
                                  IconBadge(
                                    icon: Icons.groups_outlined,
                                    background: c.actionTint,
                                    foreground: c.action,
                                    size: 50,
                                  ),
                                  const SizedBox(height: 10),
                                  Text('Aucun employé pour le moment', style: context.text.titleMedium),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Créez un compte Ambulancier ou Régulateur ci-dessus.',
                                    textAlign: TextAlign.center,
                                    style: context.text.bodySmall,
                                  ),
                                ],
                              ),
                            )
                          else
                            ...value.map(
                              (member) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _StaffCard(
                                  member: member,
                                  onToggle: () async {
                                    NajdHaptics.loginTap();
                                    try {
                                      await ref.read(staffDirectoryProvider.notifier).toggleStatus(member);
                                    } on AppFailure catch (f) {
                                      if (context.mounted) {
                                        AppFeedback.toast(context, failureMessage(l, f), error: true);
                                      }
                                    }
                                  },
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              _ => const LoadingView(),
            },
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      color: c.surfaceSunken,
      borderSide: BorderSide(color: c.line),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBadge(icon: icon, background: c.actionTint, foreground: c.action, size: 38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: context.text.headlineSmall!.copyWith(fontWeight: FontWeight.w700)),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StaffCard extends StatelessWidget {
  const _StaffCard({required this.member, required this.onToggle});

  final StaffMember member;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      color: c.surfaceSunken,
      borderSide: BorderSide(color: c.line),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    StatusPill(
                      label: member.roleLabel,
                      tone: member.role == 'RESPONDER' ? StatusTone.warning : StatusTone.info,
                    ),
                    StatusPill(
                      label: member.isActive ? 'Actif' : 'Désactivé',
                      tone: member.isActive ? StatusTone.success : StatusTone.danger,
                    ),
                  ],
                ),
              ),
              Switch(
                value: member.isActive,
                activeThumbColor: c.action,
                activeTrackColor: c.action.withValues(alpha: 0.35),
                onChanged: (_) => onToggle(),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(member.fullName, style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(member.email, style: context.text.bodySmall),
          if (member.phone != null && member.phone!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(member.phone!, style: context.text.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _CreateStaffSheet extends ConsumerStatefulWidget {
  const _CreateStaffSheet();

  @override
  ConsumerState<_CreateStaffSheet> createState() => _CreateStaffSheetState();
}

class _CreateStaffSheetState extends ConsumerState<_CreateStaffSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  String _role = 'PARAMEDIC';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(staffDirectoryProvider.notifier).createStaff(
            fullName: _name.text,
            email: _email.text,
            phone: _phone.text,
            password: _password.text,
            role: _role,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on AppFailure catch (f) {
      if (mounted) {
        setState(() => _error = failureMessage(AppLocalizations.of(context), f));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Nouveau compte employé', style: context.text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                'Cet employé se connectera sur la page de connexion unique.',
                style: context.text.bodySmall,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('Équipe Ambulance (E6)'),
                    selected: _role == 'PARAMEDIC',
                    selectedColor: c.actionTint,
                    onSelected: (_) => setState(() => _role = 'PARAMEDIC'),
                  ),
                  ChoiceChip(
                    label: const Text('Régulateur (E3)'),
                    selected: _role == 'RESPONDER',
                    selectedColor: c.actionTint,
                    onSelected: (_) => setState(() => _role = 'RESPONDER'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nom complet',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Nom requis (2 car. min).' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email professionnel',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
                validator: (v) =>
                    (v == null || !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim()))
                        ? 'Email invalide.'
                        : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone (facultatif)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Mot de passe provisoire (8 car. min)',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
                validator: (v) => (v == null || v.length < 8) ? '8 caractères minimum.' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                InlineNotice(tone: NoticeTone.danger, message: _error!),
              ],
              const SizedBox(height: 18),
              AppButton(
                label: 'Créer le compte employé',
                loading: _busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
