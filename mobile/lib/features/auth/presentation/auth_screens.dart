import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/brand/najd_haptics.dart';
import '../../../core/brand/najd_loading_overlay.dart';
import '../../../core/brand/najd_logo.dart';
import '../../../core/brand/najd_streets_backdrop.dart';
import '../../../core/brand/najd_transitions.dart';
import '../../../core/brand/paramedic_illustration.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/errors/failure_messages.dart';
import '../../../core/theme/widgets.dart';
import '../../../l10n/app_localizations.dart';
import '../data/auth_repository.dart';
import '../data/google_sign_in_service.dart';
import 'guest_emergency_screen.dart';
import 'session_controller.dart';
import 'widgets/password_strength_field.dart';

/// Écran 2 : Page de Connexion NAJD'ALERTE (équivalent 00:06 - 00:15).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> with SingleTickerProviderStateMixin {
  final _form = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _rememberMe = true;
  bool _busy = false;
  String? _error;

  late final AnimationController _enterController;
  late final Animation<double> _cardFade;
  late final Animation<Offset> _cardSlide;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..forward();

    final curve = CurvedAnimation(parent: _enterController, curve: const Cubic(0.22, 1, 0.36, 1));
    _cardFade = curve;
    _cardSlide = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(curve);
  }

  @override
  void dispose() {
    _enterController.dispose();
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    NajdHaptics.loginTap();
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).login(_identifier.text, _password.text);
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openForgotPasswordSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ForgotPasswordSheet(
        initialEmail: _identifier.text.trim(),
        onResetSuccess: (email) {
          _identifier.text = email;
          AppFeedback.toast(context, 'Mot de passe mis à jour. Vous pouvez vous connecter.');
        },
      ),
    );
  }

  Future<void> _loginWithGoogle() async {
    NajdHaptics.loginTap();
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).loginWithGoogle();
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loginWithBiometrics() async {
    NajdHaptics.loginTap();
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).loginWithBiometrics();
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openGuestEmergency() {
    NajdHaptics.heartbeat();
    Navigator.of(context).push(
      buildNajdFadeSlideRoute<void>(
        builder: (_) => const GuestEmergencyScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final topPadding = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header illustré : dégradé pêche/corail + motif carte routière du Splash,
                // logo NAJD'ALERTE (Hero morphing) à gauche, secouriste 3D à droite.
                ClipRect(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: AppColors.headerGradient(brightness),
                            ),
                          ),
                        ),
                      ),
                      // Continuité visuelle : motif discret du réseau routier issu du Splash Screen.
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: NajdStreetsMapPainter(
                              scrollProgress: 0.18,
                              subtle: true,
                              isDark: isDark,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.only(
                          top: topPadding + 14,
                          left: 20,
                          right: 12,
                          bottom: 42,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const NajdAlerteLogo(
                                    variant: NajdLogoVariant.horizontal,
                                    markSize: 38,
                                    enableHero: true,
                                  ),
                                  const SizedBox(height: 18),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? Colors.white.withValues(alpha: 0.12)
                                              : Colors.white.withValues(alpha: 0.78),
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.bolt_rounded, size: 14, color: c.action),
                                            const SizedBox(width: 4),
                                            Text(
                                              'Secours 24/7',
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontFamily: 'InstrumentSans',
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: c.ink,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const ThemeToggleButton(onPeachHeader: true),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            const ParamedicIllustration(size: 132),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Carte blanche/sombre arrondie qui remonte sur le header.
                Transform.translate(
                  offset: const Offset(0, -28),
                  child: FadeTransition(
                    opacity: _cardFade,
                    child: SlideTransition(
                      position: _cardSlide,
                      child: Container(
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                          boxShadow: [
                            BoxShadow(
                              color: c.shadow.withValues(alpha: isDark ? 0.32 : 0.06),
                              blurRadius: 24,
                              offset: const Offset(0, -6),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: AppSize.contentMax),
                            child: AutofillGroup(
                              child: Form(
                                key: _form,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Eyebrow « Connexion » + Titre gras « Bienvenue ».
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: c.actionTint,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          l.authLoginTitle,
                                          style: TextStyle(
                                            fontFamily: 'InstrumentSans',
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: c.action,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Bienvenue',
                                      style: TextStyle(
                                        fontFamily: 'BricolageGrotesque',
                                        fontSize: 30,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.5,
                                        color: c.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      l.authLoginSubtitle,
                                      style: TextStyle(
                                        fontFamily: 'InstrumentSans',
                                        fontSize: 14,
                                        color: c.inkMuted,
                                      ),
                                    ),
                                    const SizedBox(height: 22),

                                    // Champ Email ou Téléphone avec bordure corail au focus.
                                    _IdentifierField(controller: _identifier),
                                    const SizedBox(height: 14),

                                    // Champ Mot de passe avec icône cadenas et œil.
                                    _PasswordField(controller: _password, onSubmitted: _submit),
                                    const SizedBox(height: 10),

                                    // Ligne : Checkbox « Se souvenir de moi » + « Mot de passe oublié ? ».
                                    Wrap(
                                      alignment: WrapAlignment.spaceBetween,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      spacing: 8,
                                      runSpacing: 4,
                                      children: [
                                        InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () => setState(() => _rememberMe = !_rememberMe),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: Checkbox(
                                                    value: _rememberMe,
                                                    onChanged: (v) => setState(() => _rememberMe = v ?? false),
                                                    activeColor: NajdBrandColors.coral,
                                                    checkColor: Colors.white,
                                                    shape: RoundedRectangleBorder(
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    side: const BorderSide(color: Color(0xFFD1D5DB), width: 1.5),
                                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Se souvenir de moi',
                                                  style: TextStyle(
                                                    fontFamily: 'InstrumentSans',
                                                    fontSize: 13.5,
                                                    fontWeight: FontWeight.w500,
                                                    color: c.ink,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          onPressed: _busy ? null : _openForgotPasswordSheet,
                                          style: TextButton.styleFrom(
                                            foregroundColor: NajdBrandColors.coral,
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                            minimumSize: Size.zero,
                                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                          ),
                                          child: const Text(
                                            'Mot de passe oublié ?',
                                            style: TextStyle(
                                              fontFamily: 'InstrumentSans',
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    if (_error != null) ...[
                                      const SizedBox(height: 12),
                                      InlineNotice(tone: NoticeTone.danger, message: _error!),
                                    ],

                                    const SizedBox(height: 20),

                                    // Grand bouton arrondi couleur corail : « Se connecter ».
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(18),
                                        boxShadow: [
                                          BoxShadow(
                                            color: NajdBrandColors.coral.withValues(alpha: 0.28),
                                            blurRadius: 18,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: FilledButton(
                                        onPressed: _busy ? null : _submit,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: NajdBrandColors.coral,
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(double.infinity, 56),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(18),
                                          ),
                                          elevation: 0,
                                        ),
                                        child: Text(
                                          l.authLoginAction,
                                          style: const TextStyle(
                                            fontFamily: 'InstrumentSans',
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 12),

                                    Consumer(
                                      builder: (context, ref, _) {
                                        final bioStatus = ref.watch(biometricStatusProvider).value;
                                        final enrolled = bioStatus?.enrolledAccount;
                                        final buttonLabel = enrolled == null
                                            ? 'Reconnaissance faciale'
                                            : 'Visage • ${enrolled.fullName}';
                                        return OutlinedButton.icon(
                                          onPressed: _busy ? null : _loginWithBiometrics,
                                          icon: Icon(
                                            Icons.face_rounded,
                                            size: 20,
                                            color: enrolled != null ? NajdBrandColors.coral : c.ink,
                                          ),
                                          label: Text(
                                            buttonLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontFamily: 'InstrumentSans',
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: enrolled != null ? NajdBrandColors.coral : c.ink,
                                            ),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(double.infinity, 50),
                                            backgroundColor: enrolled != null
                                                ? c.actionTint
                                                : c.surface,
                                            side: BorderSide(
                                              color: enrolled != null
                                                  ? NajdBrandColors.coral.withValues(alpha: 0.45)
                                                  : const Color(0xFFE5E7EB),
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(16),
                                            ),
                                          ),
                                        );
                                      },
                                    ),

                                    const SizedBox(height: 22),

                                    if (NativeGoogleSignInService.isSupported) ...[
                                      // Séparateur « Ou continuer avec ».
                                      const Row(
                                        children: [
                                          Expanded(child: Divider(color: Color(0xFFE5E7EB), thickness: 1)),
                                          Padding(
                                            padding: EdgeInsets.symmetric(horizontal: 12),
                                            child: Text(
                                              'Ou continuer avec',
                                              style: TextStyle(
                                                fontFamily: 'InstrumentSans',
                                                fontSize: 13,
                                                fontWeight: FontWeight.w500,
                                                color: Color(0xFF6B7280),
                                              ),
                                            ),
                                          ),
                                          Expanded(child: Divider(color: Color(0xFFE5E7EB), thickness: 1)),
                                        ],
                                      ),

                                      const SizedBox(height: 16),

                                      // Bouton Google blanc arrondi avec bordure fine.
                                      _SocialLoginButton(
                                        label: 'Google',
                                        icon: const GoogleVectorIcon(size: 20),
                                        onPressed: _busy ? null : _loginWithGoogle,
                                      ),
                                      const SizedBox(height: 22),
                                    ],

                                    // Pied de carte : « Pas encore de compte ? S'inscrire ».
                                    Wrap(
                                      alignment: WrapAlignment.center,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '${l.authNoAccount} ',
                                          style: const TextStyle(
                                            fontFamily: 'InstrumentSans',
                                            fontSize: 14,
                                            color: Color(0xFF6B7280),
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: _busy ? null : () => context.go('/register'),
                                          child: const Text(
                                            "S'inscrire",
                                            style: TextStyle(
                                              fontFamily: 'InstrumentSans',
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: NajdBrandColors.coral,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),

                                    const SizedBox(height: 14),

                                    // Lien mis en avant en corail : « Appel d'urgence rapide (Invité) → ».
                                    Center(
                                      child: Material(
                                        color: c.actionTint,
                                        borderRadius: BorderRadius.circular(999),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(999),
                                          onTap: _busy ? null : _openGuestEmergency,
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.emergency_share_rounded,
                                                  size: 16,
                                                  color: c.action,
                                                ),
                                                const SizedBox(width: 8),
                                                Flexible(
                                                  child: Text(
                                                    "Appel d'urgence rapide (Invité) →",
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      fontFamily: 'InstrumentSans',
                                                      fontSize: 13.5,
                                                      fontWeight: FontWeight.w700,
                                                      color: c.action,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // État de chargement Glassmorphism (00:14 - 00:15).
          Positioned.fill(
            child: NajdLoadingOverlay(visible: _busy),
          ),
        ],
      ),
    );
  }
}

class _ForgotPasswordSheet extends ConsumerStatefulWidget {
  const _ForgotPasswordSheet({
    required this.initialEmail,
    required this.onResetSuccess,
  });

  final String initialEmail;
  final ValueChanged<String> onResetSuccess;

  @override
  ConsumerState<_ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends ConsumerState<_ForgotPasswordSheet> {
  late final TextEditingController _emailCtrl;
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _stepTwo = false;
  bool _busy = false;
  bool _obscure = true;
  String? _error;
  String? _info;
  String? _previewUrl;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final email = _emailCtrl.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'Entrez une adresse e-mail valide.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final res = await ref.read(authRepositoryProvider).requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _stepTwo = true;
        _info = res.message;
        _previewUrl = res.previewUrl;
      });
    } on AppFailure catch (f) {
      if (!mounted) return;
      setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmReset() async {
    final code = _codeCtrl.text.trim();
    final pass = _newPassCtrl.text;
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = 'Saisissez le code à 6 chiffres reçu par e-mail.');
      return;
    }
    if (pass.length < 8) {
      setState(() => _error = 'Le nouveau mot de passe doit contenir au moins 8 caractères.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).confirmPasswordReset(
        email: _emailCtrl.text.trim(),
        code: code,
        newPassword: pass,
      );
      if (!mounted) return;
      final cleanEmail = _emailCtrl.text.trim();
      Navigator.of(context).pop();
      widget.onResetSuccess(cleanEmail);
    } on AppFailure catch (f) {
      if (!mounted) return;
      setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 8,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _stepTwo ? 'Entrer le code reçu' : 'Réinitialiser le mot de passe',
              style: TextStyle(
                fontFamily: 'BricolageGrotesque',
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _stepTwo
                  ? 'Consultez votre boîte mail (${_emailCtrl.text.trim()}) puis saisissez le code à 6 chiffres et votre nouveau mot de passe.'
                  : 'Saisissez votre adresse e-mail pour recevoir un code de vérification à 6 chiffres.',
              style: TextStyle(
                fontFamily: 'InstrumentSans',
                fontSize: 14,
                color: c.inkSoft,
              ),
            ),
            const SizedBox(height: 16),
            if (!_stepTwo) ...[
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Adresse e-mail',
                  prefixIcon: Icon(Icons.alternate_email_rounded),
                ),
              ),
            ] else ...[
              if (_info != null) ...[
                InlineNotice(tone: NoticeTone.info, message: _info!),
                const SizedBox(height: 10),
              ],
              if (_previewUrl != null) ...[
                OutlinedButton.icon(
                  onPressed: () => launchUrl(Uri.parse(_previewUrl!), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Ouvrir l’e-mail envoyé (Aperçu dev)'),
                ),
                const SizedBox(height: 10),
              ],
              TextField(
                controller: _codeCtrl,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Code à 6 chiffres',
                  prefixIcon: Icon(Icons.pin_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _newPassCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'Nouveau mot de passe (min. 8 car.)',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              InlineNotice(tone: NoticeTone.danger, message: _error!),
            ],
            const SizedBox(height: 18),
            AppButton(
              label: _stepTwo ? 'Confirmer le nouveau mot de passe' : 'Envoyer le code par e-mail',
              loading: _busy,
              onPressed: _busy ? null : (_stepTwo ? _confirmReset : _sendCode),
            ),
            if (_stepTwo) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy ? null : () => setState(() {
                  _stepTwo = false;
                  _error = null;
                }),
                child: const Text('Changer d’adresse e-mail / Renvoyer'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Écran d'inscription harmonisé avec l'identité visuelle NAJD'ALERTE.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _created = false;
  int _breakTrigger = 0;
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
    final assessment = assessPassword(_password.text);
    final formValid = _form.currentState!.validate();
    if (!formValid || !assessment.isAcceptable) {
      setState(() => _breakTrigger++);
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionControllerProvider.notifier).register(
        _name.text,
        _email.text,
        _phone.text,
        _password.text,
        beforeRedirect: () async {
          if (!mounted) return;
          setState(() {
            _busy = false;
            _created = true;
          });
          await Future<void>.delayed(const Duration(milliseconds: 600));
        },
      );
    } on AppFailure catch (f) {
      if (mounted) setState(() => _error = failureMessage(AppLocalizations.of(context), f));
    } finally {
      if (mounted && !_created) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final brightness = Theme.of(context).brightness;
    final topPadding = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: c.canvas,
      body: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: EdgeInsets.only(
                top: topPadding + 14,
                left: 20,
                right: 20,
                bottom: 42,
              ),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: AppColors.headerGradient(brightness),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(child: NajdAlerteLogo(variant: NajdLogoVariant.horizontal, markSize: 36)),
                  ThemeToggleButton(onPeachHeader: true),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -24),
              child: Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                ),
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 28),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSize.contentMax),
                    child: AutofillGroup(
                      child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(l.authRegisterTitle, style: context.text.displayMedium),
                            const SizedBox(height: AppSpace.x2),
                            Text(l.authRegisterSubtitle, style: context.text.bodyMedium),
                            const SizedBox(height: AppSpace.x6),
                            TextFormField(
                              controller: _name,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.name],
                              maxLength: 120,
                              decoration: InputDecoration(
                                labelText: l.authFullName,
                                prefixIcon: const Icon(Icons.person_outline_rounded),
                                counterText: '',
                              ),
                              validator: (v) => (v == null || v.trim().length < 2) ? l.authFieldRequired : null,
                            ),
                            const SizedBox(height: AppSpace.x4),
                            _EmailField(controller: _email),
                            const SizedBox(height: AppSpace.x4),
                            TextFormField(
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.telephoneNumber],
                              maxLength: 30,
                              decoration: InputDecoration(
                                labelText: l.authPhoneOptional,
                                prefixIcon: const Icon(Icons.phone_outlined),
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: AppSpace.x4),
                            PasswordStrengthField(
                              controller: _password,
                              onSubmitted: _submit,
                              created: _created,
                              breakTrigger: _breakTrigger,
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: AppSpace.x4),
                              InlineNotice(tone: NoticeTone.danger, message: _error!),
                            ],
                            const SizedBox(height: AppSpace.x6),
                            AppButton(
                              label: _created
                                  ? l.authAccountCreated
                                  : _busy
                                  ? l.authCreatingAccount
                                  : l.authRegisterAction,
                              variant: _created ? AppButtonVariant.success : AppButtonVariant.primary,
                              icon: _created ? Icons.check_circle_outline_rounded : null,
                              loading: _busy,
                              onPressed: _created ? () {} : _submit,
                            ),
                            const SizedBox(height: AppSpace.x3),
                            AppButton(
                              label: '${l.authHaveAccount} ${l.authLoginAction}',
                              variant: AppButtonVariant.ghost,
                              onPressed: (_busy || _created) ? null : () => context.go('/login'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Conteneur animé appliquant la bordure corail (#EF533B) et un halo doux au focus.
class _AnimatedFocusField extends StatefulWidget {
  const _AnimatedFocusField({required this.builder});

  final Widget Function(BuildContext context, FocusNode focusNode, bool focused) builder;

  @override
  State<_AnimatedFocusField> createState() => _AnimatedFocusFieldState();
}

class _AnimatedFocusFieldState extends State<_AnimatedFocusField> {
  final _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted && _focused != _focusNode.hasFocus) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: _focused ? c.surface : c.surfaceSunken,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _focused ? c.action : c.line,
          width: _focused ? 1.8 : 1.0,
        ),
        boxShadow: _focused
            ? [
                BoxShadow(
                  color: c.action.withValues(alpha: 0.14),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ]
            : const [],
      ),
      child: widget.builder(context, _focusNode, _focused),
    );
  }
}

class _IdentifierField extends StatelessWidget {
  const _IdentifierField({required this.controller});

  final TextEditingController controller;

  static final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _phonePattern = RegExp(r'^[+\d][\d\s\-()]{6,}$');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _AnimatedFocusField(
      builder: (context, focusNode, focused) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.username, AutofillHints.email, AutofillHints.telephoneNumber],
          autocorrect: false,
          decoration: InputDecoration(
            hintText: 'Email ou téléphone',
            labelText: 'Email ou téléphone',
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            prefixIcon: Icon(
              Icons.mail_outline_rounded,
              color: focused ? NajdBrandColors.coral : const Color(0xFF6B7280),
            ),
          ),
          validator: (v) {
            final value = v?.trim() ?? '';
            if (value.isEmpty) return l.authFieldRequired;
            if (_emailPattern.hasMatch(value) || _phonePattern.hasMatch(value)) return null;
            return l.authEmailInvalid;
          },
        );
      },
    );
  }
}

class _EmailField extends StatelessWidget {
  const _EmailField({required this.controller});

  final TextEditingController controller;

  static final _pattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      autofillHints: const [AutofillHints.email],
      autocorrect: false,
      decoration: InputDecoration(labelText: l.authEmail, prefixIcon: const Icon(Icons.mail_outline_rounded)),
      validator: (v) {
        final value = v?.trim() ?? '';
        if (value.isEmpty) return l.authFieldRequired;
        return _pattern.hasMatch(value) ? null : l.authEmailInvalid;
      },
    );
  }
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({required this.controller, required this.onSubmitted});

  final TextEditingController controller;
  final VoidCallback onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _AnimatedFocusField(
      builder: (context, focusNode, focused) {
        return TextFormField(
          controller: widget.controller,
          focusNode: focusNode,
          obscureText: _hidden,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.password],
          onFieldSubmitted: (_) => widget.onSubmitted(),
          decoration: InputDecoration(
            labelText: l.authPassword,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            errorBorder: InputBorder.none,
            focusedErrorBorder: InputBorder.none,
            prefixIcon: Icon(
              Icons.lock_outline_rounded,
              color: focused ? NajdBrandColors.coral : const Color(0xFF6B7280),
            ),
            suffixIcon: IconButton(
              onPressed: () => setState(() => _hidden = !_hidden),
              icon: Icon(
                _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                color: const Color(0xFF6B7280),
              ),
            ),
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return l.authFieldRequired;
            return null;
          },
        );
      },
    );
  }
}

class _SocialLoginButton extends StatelessWidget {
  const _SocialLoginButton({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final Widget icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: c.surface,
        foregroundColor: c.ink,
        minimumSize: const Size(double.infinity, 52),
        side: BorderSide(color: c.line, width: 1.2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 0,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'InstrumentSans',
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: c.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
