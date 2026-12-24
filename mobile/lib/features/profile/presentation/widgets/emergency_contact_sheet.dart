import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/patient_profile.dart';
import '../controllers/emergency_contacts_controller.dart';

/// Feuille modale d'ajout ou de modification d'un contact d'urgence.
class EmergencyContactSheet extends ConsumerStatefulWidget {
  const EmergencyContactSheet({super.key, this.existing});

  final EmergencyContact? existing;

  static Future<bool> show(BuildContext context, {EmergencyContact? existing}) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EmergencyContactSheet(existing: existing),
    );
    return result ?? false;
  }

  @override
  ConsumerState<EmergencyContactSheet> createState() => _EmergencyContactSheetState();
}

class _EmergencyContactSheetState extends ConsumerState<EmergencyContactSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _relationship;
  late final TextEditingController _phone;
  late bool _isPrimary;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _name = TextEditingController(text: c?.fullName ?? '');
    _relationship = TextEditingController(text: c?.relationship ?? '');
    _phone = TextEditingController(text: c?.phone ?? '');
    _isPrimary = c?.isPrimary ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final input = EmergencyContactInput(
        fullName: _name.text,
        relationship: _relationship.text,
        phone: _phone.text,
        isPrimary: _isPrimary,
      );
      final ctrl = ref.read(emergencyContactsControllerProvider.notifier);
      if (widget.existing == null) {
        await ctrl.create(input);
      } else {
        await ctrl.updateContact(widget.existing!.id, input);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final isEdit = widget.existing != null;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.x2, AppSpace.gutter, AppSpace.x6),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(isEdit ? l.profileEditContact : l.profileAddContact, style: context.text.headlineMedium),
              const SizedBox(height: AppSpace.x1),
              Text(l.profileContactsSubtitle, style: context.text.bodyMedium),
              const SizedBox(height: AppSpace.x6),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 120,
                decoration: InputDecoration(
                  labelText: l.profileContactName,
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  counterText: '',
                ),
                validator: (v) => (v == null || v.trim().length < 2) ? l.authFieldRequired : null,
              ),
              const SizedBox(height: AppSpace.x4),
              TextFormField(
                controller: _relationship,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: l.profileContactRelationship,
                  prefixIcon: const Icon(Icons.group_outlined),
                  counterText: '',
                ),
              ),
              const SizedBox(height: AppSpace.x4),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.done,
                maxLength: 30,
                decoration: InputDecoration(
                  labelText: l.profileContactPhone,
                  prefixIcon: const Icon(Icons.phone_outlined),
                  counterText: '',
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? l.authFieldRequired : null,
              ),
              const SizedBox(height: AppSpace.x4),
              AppCard(
                color: context.colors.canvas,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4, vertical: AppSpace.x2),
                child: SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.profileContactPrimaryToggle, style: context.text.titleSmall),
                  subtitle: Text(l.profileContactPrimaryHint, style: context.text.bodySmall),
                  value: _isPrimary,
                  onChanged: _busy ? null : (v) => setState(() => _isPrimary = v),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpace.x4),
                InlineNotice(tone: NoticeTone.danger, message: _error!),
              ],
              const SizedBox(height: AppSpace.x6),
              AppButton(label: l.commonSave, loading: _busy, onPressed: _submit),
              const SizedBox(height: AppSpace.x2),
              AppButton(
                label: l.commonCancel,
                variant: AppButtonVariant.secondary,
                onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
