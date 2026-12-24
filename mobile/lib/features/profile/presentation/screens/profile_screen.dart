import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/najd_haptics.dart';
import '../../../../core/brand/najd_logo.dart';
import '../../../../core/brand/najd_transitions.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../../auth/presentation/session_controller.dart';
import '../../../auth/presentation/widgets/biometric_security_card.dart';
import '../../../triage/presentation/voice_triage_screen.dart';
import '../../domain/patient_profile.dart';
import '../controllers/emergency_contacts_controller.dart';
import '../controllers/profile_controller.dart';
import '../widgets/colleague_module_placeholder_tab.dart';
import '../widgets/completion_banner.dart';
import '../widgets/emergency_contact_card.dart';
import '../widgets/emergency_contact_sheet.dart';
import '../widgets/medical_id_card.dart';
import '../widgets/privacy_shield_card.dart';
import '../widgets/profile_edit_sheet.dart';
import '../widgets/sos_hold_command_center.dart';
import 'voice_triage_history_screen.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  int _navIndex = 0;
  int _tabIndex = 0;
  String? _busyContactId;

  Future<void> _openEditProfile(PatientProfile profile) async {
    final saved = await ProfileEditSheet.show(context, profile);
    if (saved && mounted) {
      AppFeedback.toast(context, AppLocalizations.of(context).profileSaveSuccess);
    }
  }

  Future<void> _openContactSheet({EmergencyContact? existing}) async {
    final saved = await EmergencyContactSheet.show(context, existing: existing);
    if (saved && mounted) {
      AppFeedback.toast(context, AppLocalizations.of(context).profileContactSaved);
    }
  }

  Future<void> _setPrimary(EmergencyContact contact) async {
    setState(() => _busyContactId = contact.id);
    try {
      await ref.read(emergencyContactsControllerProvider.notifier).setPrimary(contact);
      if (mounted) {
        AppFeedback.toast(context, AppLocalizations.of(context).profileContactPrimaryUpdated);
      }
    } on AppFailure catch (f) {
      if (mounted) {
        AppFeedback.toast(context, failureMessage(AppLocalizations.of(context), f), error: true);
      }
    } finally {
      if (mounted) setState(() => _busyContactId = null);
    }
  }

  Future<void> _deleteContact(EmergencyContact contact) async {
    final l = AppLocalizations.of(context);
    final ok = await AppFeedback.confirm(
      context,
      title: l.profileDeleteContactTitle,
      body: l.profileDeleteContactBody(contact.fullName),
      confirmLabel: l.commonDelete,
      cancelLabel: l.commonCancel,
      danger: true,
    );
    if (!ok || !mounted) return;

    setState(() => _busyContactId = contact.id);
    try {
      await ref.read(emergencyContactsControllerProvider.notifier).deleteContact(contact.id);
      if (mounted) {
        AppFeedback.toast(context, l.profileContactDeleted);
      }
    } on AppFailure catch (f) {
      if (mounted) {
        AppFeedback.toast(context, failureMessage(l, f), error: true);
      }
    } finally {
      if (mounted) setState(() => _busyContactId = null);
    }
  }

  Future<void> _confirmLogout() async {
    final l = AppLocalizations.of(context);
    final ok = await AppFeedback.confirm(
      context,
      title: l.authLogoutTitle,
      body: l.authLogoutBody,
      confirmLabel: l.authLogoutConfirm,
      cancelLabel: l.commonCancel,
      danger: true,
    );
    if (ok && mounted) {
      await ref.read(sessionControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final profileState = ref.watch(profileControllerProvider);
    final contactsState = ref.watch(emergencyContactsControllerProvider);

    Widget buildSosBody() {
      return switch (profileState) {
        AsyncError(:final error) when !profileState.hasValue => ErrorView(
          message: failureMessage(l, error is AppFailure ? error : UnexpectedFailure(error)),
          onRetry: () {
            ref.read(profileControllerProvider.notifier).refresh();
            ref.read(emergencyContactsControllerProvider.notifier).refresh();
          },
        ),
        _ when !profileState.hasValue => const LoadingView(),
        AsyncData(:final value) => _ProfileBody(
          profile: value,
          contactsState: contactsState,
          tabIndex: _tabIndex,
          busyContactId: _busyContactId,
          onTabChanged: (i) => setState(() => _tabIndex = i),
          onRefresh: () async {
            await Future.wait([
              ref.read(profileControllerProvider.notifier).refresh(),
              ref.read(emergencyContactsControllerProvider.notifier).refresh(),
            ]);
          },
          onEditProfile: () => _openEditProfile(value),
          onAddContact: () => _openContactSheet(),
          onEditContact: (c) => _openContactSheet(existing: c),
          onSetPrimary: _setPrimary,
          onDeleteContact: _deleteContact,
          onRetryContacts: () => ref.read(emergencyContactsControllerProvider.notifier).refresh(),
          onLogout: _confirmLogout,
        ),
        _ => const LoadingView(),
      };
    }

    return Scaffold(
      body: SafeArea(
        child: switch (_navIndex) {
          0 => buildSosBody(),
          1 => const ColleagueModulePlaceholderTab(
            moduleCode: 'Module E2',
            title: 'SOS et historique',
            subtitle: 'Envoi SOS géolocalisé à l’hôpital et suivi de l’historique des décisions.',
            sensorLabel: 'GPS (Position du patient)',
            icon: Icons.history_rounded,
            plannedFeatures: [
              'Envoyer le SOS à l’hôpital avec position GPS ou adresse saisie.',
              'Afficher la décision de régulation et l’historique complet des alertes.',
            ],
          ),
          2 => const ColleagueModulePlaceholderTab(
            moduleCode: 'Module E4',
            title: 'Rendez-vous',
            subtitle: 'Demande de créneau hospitalier, consultation des réponses et annulation.',
            sensorLabel: 'Capteur de lumière (Lisibilité)',
            icon: Icons.calendar_month_rounded,
            plannedFeatures: [
              'Demander un créneau médical à l’hôpital.',
              'Consulter la réponse et annuler selon les règles prévues.',
            ],
          ),
          _ => const ColleagueModulePlaceholderTab(
            moduleCode: 'Module E5',
            title: 'Rappels de médicaments',
            subtitle: 'Gestion des rappels thérapeutiques et confirmation de prise.',
            sensorLabel: 'Accéléromètre (Geste facultatif de report)',
            icon: Icons.medication_rounded,
            plannedFeatures: [
              'Créer, afficher, modifier et supprimer les rappels du patient.',
              'Recevoir une notification et confirmer manuellement la prise.',
            ],
          ),
        },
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
          selectedIndex: _navIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (idx) {
            NajdHaptics.loginTap();
            setState(() => _navIndex = idx);
          },
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.emergency_outlined, color: c.inkMuted),
              selectedIcon: Icon(Icons.emergency_rounded, color: c.action),
              label: 'SOS',
              tooltip: 'Urgence SOS & Passeport médical',
            ),
            NavigationDestination(
              icon: Icon(Icons.history_outlined, color: c.inkMuted),
              selectedIcon: Icon(Icons.history_rounded, color: c.action),
              label: 'Historique',
              tooltip: 'Historique des urgences',
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined, color: c.inkMuted),
              selectedIcon: Icon(Icons.calendar_month_rounded, color: c.action),
              label: 'Rendez-vous',
              tooltip: 'Rendez-vous médicaux',
            ),
            NavigationDestination(
              icon: Icon(Icons.medication_outlined, color: c.inkMuted),
              selectedIcon: Icon(Icons.medication_rounded, color: c.action),
              label: 'Rappels',
              tooltip: 'Rappels de médicaments',
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileBody extends StatelessWidget {
  const _ProfileBody({
    required this.profile,
    required this.contactsState,
    required this.tabIndex,
    required this.busyContactId,
    required this.onTabChanged,
    required this.onRefresh,
    required this.onEditProfile,
    required this.onAddContact,
    required this.onEditContact,
    required this.onSetPrimary,
    required this.onDeleteContact,
    required this.onRetryContacts,
    required this.onLogout,
  });

  final PatientProfile profile;
  final AsyncValue<List<EmergencyContact>> contactsState;
  final int tabIndex;
  final String? busyContactId;
  final ValueChanged<int> onTabChanged;
  final Future<void> Function() onRefresh;
  final VoidCallback onEditProfile;
  final VoidCallback onAddContact;
  final ValueChanged<EmergencyContact> onEditContact;
  final ValueChanged<EmergencyContact> onSetPrimary;
  final ValueChanged<EmergencyContact> onDeleteContact;
  final VoidCallback onRetryContacts;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final contacts = contactsState.value ?? const <EmergencyContact>[];
    EmergencyContact? primaryContact;
    for (final contact in contacts) {
      if (contact.isPrimary) {
        primaryContact = contact;
        break;
      }
    }
    final completion = profile.completionPercent(hasPrimaryContact: primaryContact != null);
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpace.x10),
        children: [
          // En-tête prestigieux NAJD'ALERTE aux couleurs du logo
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: AppColors.headerGradient(brightness),
              ),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
              border: Border(bottom: BorderSide(color: c.line)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 20),
            child: ContentFrame(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const NajdAlerteLogo(
                        variant: NajdLogoVariant.markOnly,
                        markSize: 32,
                        showTagline: false,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l.profileGreeting(profile.firstName),
                              style: context.text.titleSmall!.copyWith(
                                color: c.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'NAJD\'ALERTE • Espace Urgences',
                              style: context.text.bodySmall!.copyWith(color: c.inkSoft),
                            ),
                          ],
                        ),
                      ),
                      const ThemeToggleButton(onPeachHeader: true),
                      const SizedBox(width: 2),
                      const AccountMenuButton(),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: Text(l.profileTitle, style: context.text.headlineLarge)),
                      AppButton(
                        label: l.commonEdit,
                        icon: Icons.edit_outlined,
                        variant: AppButtonVariant.secondary,
                        expand: false,
                        compact: true,
                        onPressed: onEditProfile,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(l.profileSubtitle, style: context.text.bodyMedium!.copyWith(color: c.inkSoft)),
                ],
              ),
            ),
          ),

          ContentFrame(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpace.x4),
                SosHoldCommandCenter(
                  profile: profile,
                  primaryContact: primaryContact,
                  onAddPrimaryContact: onAddContact,
                ),
                const SizedBox(height: AppSpace.x4),

                // Accès Triage Vocal IA & Historique des vocales
                Material(
                  color: isDark ? const Color(0xFF1A222E) : NajdBrandColors.charcoal,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    onTap: () {
                      NajdHaptics.loginTap();
                      Navigator.of(context).push(
                        buildNajdFadeSlideRoute<void>(builder: (_) => const VoiceTriageScreen()),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: const BoxDecoration(
                              color: NajdBrandColors.coral,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.mic_rounded, color: Colors.white, size: 24),
                          ),
                          const SizedBox(width: 14),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Décrire l'urgence à la voix",
                                  style: TextStyle(
                                    fontFamily: 'BricolageGrotesque',
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Triage IA • Fiche SAMU transmise avec votre dossier',
                                  style: TextStyle(
                                    fontFamily: 'InstrumentSans',
                                    fontSize: 12.5,
                                    color: Color(0xFFD1D5DB),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 15),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.x3),
                AppButton(
                  label: 'Historique des vocales',
                  icon: Icons.history_rounded,
                  variant: AppButtonVariant.secondary,
                  onPressed: () {
                    NajdHaptics.loginTap();
                    Navigator.of(context).push(
                      buildNajdFadeSlideRoute<void>(builder: (_) => const VoiceTriageHistoryScreen()),
                    );
                  },
                ),
                const SizedBox(height: AppSpace.x5),

                PrivacyShieldWrapper(
                  child: MedicalIdCard(
                    profile: profile,
                    primaryContact: primaryContact,
                    isReady: completion >= 80,
                    onEditTap: onEditProfile,
                  ),
                ),
                const SizedBox(height: AppSpace.x3),
                CompletionBanner(percent: completion, onAction: onEditProfile),
                const SizedBox(height: AppSpace.x4),
                _SegmentedTabs(
                  selectedIndex: tabIndex,
                  medicalLabel: l.profileTabMedical,
                  contactsLabel: l.profileTabContacts(contacts.length),
                  onChanged: onTabChanged,
                ),
                const SizedBox(height: AppSpace.x5),
                AnimatedSwitcher(
                  duration: AppMotion.normal,
                  switchInCurve: AppMotion.standard,
                  child: tabIndex == 0
                      ? _MedicalTab(
                          key: const ValueKey('medical-tab'),
                          profile: profile,
                          onEdit: onEditProfile,
                          onLogout: onLogout,
                        )
                      : _ContactsTab(
                          key: const ValueKey('contacts-tab'),
                          contactsState: contactsState,
                          busyContactId: busyContactId,
                          onAdd: onAddContact,
                          onEdit: onEditContact,
                          onSetPrimary: onSetPrimary,
                          onDelete: onDeleteContact,
                          onRetry: onRetryContacts,
                          onLogout: onLogout,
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

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.selectedIndex,
    required this.medicalLabel,
    required this.contactsLabel,
    required this.onChanged,
  });

  final int selectedIndex;
  final String medicalLabel;
  final String contactsLabel;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.x1),
      decoration: BoxDecoration(
        color: c.surfaceSunken,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: medicalLabel,
              icon: Icons.favorite_border_rounded,
              selected: selectedIndex == 0,
              onTap: () => onChanged(0),
            ),
          ),
          Expanded(
            child: _SegmentButton(
              label: contactsLabel,
              icon: Icons.group_outlined,
              selected: selectedIndex == 1,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        padding: const EdgeInsets.symmetric(vertical: AppSpace.x3, horizontal: AppSpace.x2),
        decoration: BoxDecoration(
          color: selected ? c.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.md),
          boxShadow: selected ? c.shadowCard : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: selected ? c.action : c.inkMuted),
            const SizedBox(width: AppSpace.x2),
            Flexible(
              child: Text(
                label,
                style: context.text.titleSmall!.copyWith(
                  color: selected ? c.ink : c.inkMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicalTab extends StatelessWidget {
  const _MedicalTab({
    super.key,
    required this.profile,
    required this.onEdit,
    required this.onLogout,
  });

  final PatientProfile profile;
  final VoidCallback onEdit;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;

    final dobText = profile.dateOfBirth == null
        ? l.commonNotProvided
        : '${Formatters.dateLong(profile.dateOfBirth!)} (${l.profileAgeYears(Formatters.computeAge(profile.dateOfBirth!))})';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Confidentialité & Capteur'),
        const PrivacyShieldControlCard(),
        const SizedBox(height: AppSpace.x3),
        const BiometricSecurityCard(),
        const SizedBox(height: AppSpace.x5),
        SectionLabel(l.profileSectionIdentity),
        AppCard(
          child: Column(
            children: [
              InfoRow(label: l.profileFullName, value: profile.fullName),
              const Divider(),
              InfoRow(label: l.profileEmail, value: profile.email, selectable: true),
              const Divider(),
              InfoRow(label: l.profilePhone, value: profile.phone ?? l.commonNotProvided, selectable: true),
              const Divider(),
              InfoRow(label: l.profileDateOfBirth, value: dobText),
              const Divider(),
              InfoRow(label: l.profileGender, value: profile.gender?.label(l) ?? l.commonNotProvided),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x6),
        SectionLabel(l.profileSectionAddress),
        AppCard(
          child: Column(
            children: [
              InfoRow(label: l.profileAddress, value: profile.address ?? l.commonNotProvided),
              const Divider(),
              InfoRow(label: l.profileCity, value: profile.city ?? l.commonNotProvided),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x6),
        SectionLabel(l.profileSectionMedical),
        PrivacyShieldWrapper(
          compact: true,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(l.profileBloodType, style: context.text.bodyMedium)),
                    StatusPill(
                      label: profile.bloodType?.label ?? l.profileBloodTypeUnknown,
                      tone: profile.bloodType != null ? StatusTone.info : StatusTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x4),
                const Divider(),
                const SizedBox(height: AppSpace.x4),
                Text(l.profileAllergies, style: context.text.bodyMedium),
                const SizedBox(height: AppSpace.x2),
                if (profile.hasAllergies)
                  InlineNotice(tone: NoticeTone.danger, message: profile.allergies!)
                else
                  Text(l.profileAllergiesEmpty, style: context.text.bodyLarge!.copyWith(color: c.inkSoft)),
                const SizedBox(height: AppSpace.x4),
                const Divider(),
                const SizedBox(height: AppSpace.x4),
                Text(l.profileMedicalNotes, style: context.text.bodyMedium),
                const SizedBox(height: AppSpace.x2),
                Text(
                  profile.medicalNotes ?? l.profileMedicalNotesEmpty,
                  style: context.text.bodyLarge!.copyWith(
                    color: profile.medicalNotes == null ? c.inkMuted : c.ink,
                  ),
                ),
                if (profile.updatedAt != null) ...[
                  const SizedBox(height: AppSpace.x4),
                  Text(
                    l.profileUpdatedAt(Formatters.relative(l, profile.updatedAt!)),
                    style: context.text.bodySmall,
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.x5),
        AppButton(
          label: l.profileEditAction,
          icon: Icons.edit_outlined,
          onPressed: onEdit,
        ),
        const SizedBox(height: AppSpace.x6),
        SectionLabel(l.profileSectionAccount),
        AppButton(
          label: l.authLogout,
          icon: Icons.logout_rounded,
          variant: AppButtonVariant.secondary,
          onPressed: onLogout,
        ),
      ],
    );
  }
}

class _ContactsTab extends StatelessWidget {
  const _ContactsTab({
    super.key,
    required this.contactsState,
    required this.busyContactId,
    required this.onAdd,
    required this.onEdit,
    required this.onSetPrimary,
    required this.onDelete,
    required this.onRetry,
    required this.onLogout,
  });

  final AsyncValue<List<EmergencyContact>> contactsState;
  final String? busyContactId;
  final VoidCallback onAdd;
  final ValueChanged<EmergencyContact> onEdit;
  final ValueChanged<EmergencyContact> onSetPrimary;
  final ValueChanged<EmergencyContact> onDelete;
  final VoidCallback onRetry;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(
          l.profileContactsTitle,
          trailing: AppButton(
            label: l.commonAdd,
            icon: Icons.add_rounded,
            compact: true,
            expand: false,
            onPressed: onAdd,
          ),
        ),
        switch (contactsState) {
          AsyncError(:final error) when !contactsState.hasValue => AppCard(
            child: InlineNotice(
              tone: NoticeTone.danger,
              message: failureMessage(l, error is AppFailure ? error : UnexpectedFailure(error)),
              action: AppButton(
                label: l.commonRetry,
                compact: true,
                expand: false,
                variant: AppButtonVariant.secondary,
                onPressed: onRetry,
              ),
            ),
          ),
          _ when !contactsState.hasValue => const AppCard(child: SizedBox(height: 120, child: LoadingView())),
          AsyncData(:final value) when value.isEmpty => AppCard(
            child: MessageView(
              icon: Icons.person_add_alt_1_outlined,
              title: l.profileContactsEmptyTitle,
              body: l.profileContactsEmptyBody,
              actionLabel: l.profileAddContact,
              onAction: onAdd,
            ),
          ),
          AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < value.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpace.x3),
                EmergencyContactCard(
                  contact: value[i],
                  busy: busyContactId == value[i].id,
                  onEdit: () => onEdit(value[i]),
                  onSetPrimary: () => onSetPrimary(value[i]),
                  onDelete: () => onDelete(value[i]),
                ),
              ],
              const SizedBox(height: AppSpace.x5),
              AppButton(
                label: l.profileAddContact,
                icon: Icons.add_rounded,
                onPressed: onAdd,
              ),
            ],
          ),
          _ => const LoadingView(),
        },
        const SizedBox(height: AppSpace.x6),
        SectionLabel(l.profileSectionAccount),
        AppButton(
          label: l.authLogout,
          icon: Icons.logout_rounded,
          variant: AppButtonVariant.secondary,
          onPressed: onLogout,
        ),
      ],
    );
  }
}
