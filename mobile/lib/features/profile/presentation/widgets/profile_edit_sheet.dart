import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/theme/widgets.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/patient_profile.dart';
import '../controllers/profile_controller.dart';

/// Feuille modale d'édition du profil patient (coordonnées et informations médicales).
class ProfileEditSheet extends ConsumerStatefulWidget {
  const ProfileEditSheet({super.key, required this.profile});

  final PatientProfile profile;

  static Future<bool> show(BuildContext context, PatientProfile profile) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProfileEditSheet(profile: profile),
    );
    return result ?? false;
  }

  @override
  ConsumerState<ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends ConsumerState<ProfileEditSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _fullName;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _allergies;
  late final TextEditingController _medicalNotes;

  DateTime? _dateOfBirth;
  Gender? _gender;
  BloodType? _bloodType;
  bool _busy = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _fullName = TextEditingController(text: p.fullName);
    _phone = TextEditingController(text: p.phone ?? '');
    _address = TextEditingController(text: p.address ?? '');
    _city = TextEditingController(text: p.city ?? '');
    _allergies = TextEditingController(text: p.allergies ?? '');
    _medicalNotes = TextEditingController(text: p.medicalNotes ?? '');
    _dateOfBirth = p.dateOfBirth;
    _gender = p.gender;
    _bloodType = p.bloodType;
  }

  @override
  void dispose() {
    _fullName.dispose();
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    _allergies.dispose();
    _medicalNotes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _dateOfBirth ?? DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? initial : now.subtract(const Duration(days: 365)),
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      locale: const Locale('fr'),
    );
    if (picked != null && mounted) {
      setState(() => _dateOfBirth = picked);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    try {
      await ref.read(profileControllerProvider.notifier).save(
        UpdateProfileInput(
          fullName: _fullName.text,
          phone: _phone.text,
          dateOfBirth: _dateOfBirth,
          gender: _gender,
          address: _address.text,
          city: _city.text,
          bloodType: _bloodType,
          allergies: _allergies.text,
          medicalNotes: _medicalNotes.text,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ValidationFailure catch (f) {
      if (mounted) {
        setState(() {
          _fieldErrors = f.fields;
          _error = failureMessage(AppLocalizations.of(context), f);
        });
      }
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.x2, AppSpace.gutter, AppSpace.x6),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.profileEditTitle, style: context.text.headlineMedium),
                const SizedBox(height: AppSpace.x1),
                Text(l.profileEditSubtitle, style: context.text.bodyMedium),
                const SizedBox(height: AppSpace.x6),
                SectionLabel(l.profileSectionIdentity),
                TextFormField(
                  controller: _fullName,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: l.profileFullName,
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                    counterText: '',
                    errorText: _fieldErrors['fullName'],
                  ),
                  validator: (v) => (v == null || v.trim().length < 2) ? l.authFieldRequired : null,
                ),
                const SizedBox(height: AppSpace.x4),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  maxLength: 30,
                  decoration: InputDecoration(
                    labelText: l.profilePhone,
                    prefixIcon: const Icon(Icons.phone_outlined),
                    counterText: '',
                    errorText: _fieldErrors['phone'],
                  ),
                ),
                const SizedBox(height: AppSpace.x4),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: l.profileDateOfBirth,
                      prefixIcon: const Icon(Icons.calendar_today_outlined),
                      errorText: _fieldErrors['dateOfBirth'],
                      suffixIcon: _dateOfBirth == null
                          ? const Icon(Icons.keyboard_arrow_down_rounded, size: 20)
                          : IconButton(
                              tooltip: l.profileClearDate,
                              onPressed: () => setState(() => _dateOfBirth = null),
                              icon: const Icon(Icons.close_rounded, size: 18),
                            ),
                    ),
                    child: Text(
                      _dateOfBirth == null
                          ? l.profileSelectDate
                          : '${Formatters.dateLong(_dateOfBirth!)} (${l.profileAgeYears(Formatters.computeAge(_dateOfBirth!))})',
                      style: _dateOfBirth == null
                          ? context.text.bodyLarge!.copyWith(color: c.inkMuted)
                          : context.text.bodyLarge,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.x4),
                DropdownButtonFormField<Gender?>(
                  initialValue: _gender,
                  decoration: InputDecoration(
                    labelText: l.profileGender,
                    prefixIcon: const Icon(Icons.wc_rounded),
                  ),
                  items: [
                    DropdownMenuItem<Gender?>(value: null, child: Text(l.commonNotProvided)),
                    ...Gender.values.map(
                      (g) => DropdownMenuItem<Gender?>(value: g, child: Text(g.label(l))),
                    ),
                  ],
                  onChanged: (v) => setState(() => _gender = v),
                ),
                const SizedBox(height: AppSpace.x6),
                SectionLabel(l.profileSectionAddress),
                TextFormField(
                  controller: _address,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  maxLength: 255,
                  decoration: InputDecoration(
                    labelText: l.profileAddress,
                    prefixIcon: const Icon(Icons.location_on_outlined),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: AppSpace.x4),
                TextFormField(
                  controller: _city,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: l.profileCity,
                    prefixIcon: const Icon(Icons.location_city_rounded),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: AppSpace.x6),
                SectionLabel(l.profileSectionMedical),
                DropdownButtonFormField<BloodType?>(
                  initialValue: _bloodType,
                  decoration: InputDecoration(
                    labelText: l.profileBloodType,
                    prefixIcon: Icon(Icons.water_drop_rounded, color: c.action),
                  ),
                  items: [
                    DropdownMenuItem<BloodType?>(value: null, child: Text(l.profileBloodTypeUnknown)),
                    ...BloodType.values.map(
                      (b) => DropdownMenuItem<BloodType?>(value: b, child: Text(b.label)),
                    ),
                  ],
                  onChanged: (v) => setState(() => _bloodType = v),
                ),
                const SizedBox(height: AppSpace.x4),
                TextFormField(
                  controller: _allergies,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 2,
                  maxLength: 500,
                  decoration: InputDecoration(
                    labelText: l.profileAllergies,
                    prefixIcon: const Icon(Icons.warning_amber_rounded),
                  ),
                ),
                const SizedBox(height: AppSpace.x4),
                TextFormField(
                  controller: _medicalNotes,
                  textCapitalization: TextCapitalization.sentences,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: InputDecoration(
                    labelText: l.profileMedicalNotes,
                    prefixIcon: const Icon(Icons.medical_services_outlined),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: AppSpace.x4),
                  InlineNotice(tone: NoticeTone.danger, message: _error!),
                ],
                const SizedBox(height: AppSpace.x6),
                AppButton(label: l.commonSave, loading: _busy, onPressed: _save),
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
      ),
    );
  }
}
