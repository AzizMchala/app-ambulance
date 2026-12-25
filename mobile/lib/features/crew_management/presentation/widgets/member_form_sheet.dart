import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/crew_repository.dart';
import '../../domain/crew.dart';

class MemberFormSheet extends ConsumerStatefulWidget {
  const MemberFormSheet({super.key, this.member});

  final CrewMember? member;

  @override
  ConsumerState<MemberFormSheet> createState() => _MemberFormSheetState();
}

class _MemberFormSheetState extends ConsumerState<MemberFormSheet> {
  final _form = GlobalKey<FormState>();
  late final _firstName = TextEditingController(text: widget.member?.firstName);
  late final _lastName = TextEditingController(text: widget.member?.lastName);
  late final _phone = TextEditingController(text: widget.member?.phone);
  late final _email = TextEditingController(text: widget.member?.email);
  late final _qualification = TextEditingController(text: widget.member?.qualification);
  late CrewRole? _role = widget.member?.role;
  bool _saving = false;
  AppFailure? _failure;

  @override
  void dispose() {
    for (final c in [_firstName, _lastName, _phone, _email, _qualification]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _optional(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  String? _error(String field) => switch (_failure) {
    ValidationFailure(:final fields) => fields[field],
    _ => null,
  };

  Future<void> _save() async {
    setState(() => _failure = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(crewRepositoryProvider)
          .saveMember(
            widget.member?.id,
            CrewMember(
              id: '',
              firstName: _firstName.text.trim(),
              lastName: _lastName.text.trim(),
              role: _role!,
              phone: _optional(_phone),
              email: _optional(_email),
              qualification: _optional(_qualification),
              ambulanceId: widget.member?.ambulanceId,
            ),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on AppFailure catch (f) {
      if (mounted) setState(() => _failure = f);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failure = _failure;
    String? required(String? v) => v == null || v.trim().isEmpty ? 'Champ obligatoire' : null;
    const gap = SizedBox(height: AppSpace.x3);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.member == null ? 'Nouveau membre' : 'Modifier le membre', style: context.text.headlineSmall),
              const SizedBox(height: AppSpace.x4),
              if (failure != null) ...[
                InlineNotice(tone: NoticeTone.danger, message: failureMessage(AppLocalizations.of(context), failure)),
                gap,
              ],
              TextFormField(
                controller: _firstName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: 'Prénom', errorText: _error('firstName')),
                validator: required,
              ),
              gap,
              TextFormField(
                controller: _lastName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: 'Nom', errorText: _error('lastName')),
                validator: required,
              ),
              gap,
              DropdownButtonFormField<CrewRole>(
                initialValue: _role,
                decoration: const InputDecoration(labelText: 'Fonction'),
                items: [for (final r in CrewRole.values) DropdownMenuItem(value: r, child: Text(r.label))],
                onChanged: (r) => _role = r,
                validator: (r) => r == null ? 'Choisissez une fonction' : null,
              ),
              gap,
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: 'Téléphone (facultatif)', errorText: _error('phone')),
              ),
              gap,
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: 'E-mail (facultatif)', errorText: _error('email')),
              ),
              gap,
              TextFormField(
                controller: _qualification,
                decoration: const InputDecoration(labelText: 'Qualification (facultatif)'),
              ),
              const SizedBox(height: AppSpace.x5),
              AppButton(label: 'Enregistrer', loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
