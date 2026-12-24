import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/errors/failure_messages.dart';
import '../../../core/theme/widgets.dart';
import '../../../l10n/app_localizations.dart';
import 'session_controller.dart';

/// Écran unique de connexion et d'inscription par e-mail et mot de passe.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  static final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registering = false;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final session = ref.read(sessionControllerProvider.notifier);
    try {
      if (_registering) {
        await session.register(_name.text, _email.text, _password.text);
      } else {
        await session.login(_email.text, _password.text);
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

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.x8),
            child: ContentFrame(
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconBadge(
                        icon: Icons.medication_rounded,
                        background: c.action,
                        foreground: c.onAction,
                        size: 60,
                      ),
                    ),
                    const SizedBox(height: AppSpace.x5),
                    Text(_registering ? l.authRegisterTitle : l.authLoginTitle, style: context.text.headlineLarge),
                    const SizedBox(height: AppSpace.x1),
                    Text('Vos rappels de médicaments, à l\'heure choisie.', style: context.text.bodyMedium),
                    const SizedBox(height: AppSpace.x6),
                    if (_registering) ...[
                      TextFormField(
                        controller: _name,
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: l.authFullName,
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                        ),
                        validator: (v) => (v ?? '').trim().length < 2 ? l.authFieldRequired : null,
                      ),
                      const SizedBox(height: AppSpace.x4),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: l.authEmail,
                        prefixIcon: const Icon(Icons.mail_outline_rounded),
                      ),
                      validator: (v) => _emailRe.hasMatch((v ?? '').trim()) ? null : l.authEmailInvalid,
                    ),
                    const SizedBox(height: AppSpace.x4),
                    TextFormField(
                      controller: _password,
                      obscureText: _hidePassword,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: l.authPassword,
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _hidePassword ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
                          onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                        ),
                      ),
                      validator: (v) {
                        final value = v ?? '';
                        if (value.isEmpty) return l.authFieldRequired;
                        if (_registering && value.length < 8) return l.authPasswordTooShort;
                        return null;
                      },
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpace.x4),
                      InlineNotice(tone: NoticeTone.danger, message: _error!),
                    ],
                    const SizedBox(height: AppSpace.x6),
                    AppButton(
                      label: _registering ? l.authRegisterAction : l.authLoginAction,
                      loading: _busy,
                      onPressed: _submit,
                    ),
                    const SizedBox(height: AppSpace.x2),
                    AppButton(
                      label: _registering ? '${l.authHaveAccount} ${l.authLoginAction}' : l.authCreateAccount,
                      variant: AppButtonVariant.ghost,
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _registering = !_registering;
                              _error = null;
                            }),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
