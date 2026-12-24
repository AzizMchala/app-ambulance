import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';

enum PasswordStrength { empty, tooShort, weak, fair, strong }

@immutable
class PasswordAssessment {
  const PasswordAssessment({required this.strength, required this.isCommonPattern});

  final PasswordStrength strength;
  final bool isCommonPattern;

  bool get isAcceptable => strength == PasswordStrength.fair || strength == PasswordStrength.strong;
}

/// Évalue la robustesse d'un mot de passe sans jamais exposer la saisie.
PasswordAssessment assessPassword(String raw) {
  if (raw.isEmpty) {
    return const PasswordAssessment(strength: PasswordStrength.empty, isCommonPattern: false);
  }
  if (raw.length < 8) {
    return const PasswordAssessment(strength: PasswordStrength.tooShort, isCommonPattern: false);
  }

  final lower = raw.toLowerCase().trim();
  const commonTokens = [
    'password',
    'motdepasse',
    '123456',
    '12345678',
    '123456789',
    'azerty',
    'qwerty',
    'admin',
    'urgence',
    'urgences',
    'bonjour',
    '000000',
  ];

  final words = lower.split(RegExp(r'[\s\-_]+')).where((w) => w.length >= 2).length;
  final hasCommonToken = commonTokens.any((t) => lower.contains(t)) && raw.length < 14 && words <= 1;
  final onlyDigits = RegExp(r'^\d+$').hasMatch(raw);
  final repeatedChars = RegExp(r'^(.)\1+$').hasMatch(raw) || raw.runes.toSet().length <= 2;

  if (hasCommonToken || onlyDigits || repeatedChars) {
    return const PasswordAssessment(strength: PasswordStrength.weak, isCommonPattern: true);
  }

  final hasUpper = RegExp(r'[A-Z]').hasMatch(raw);
  final hasLower = RegExp(r'[a-z]').hasMatch(raw);
  final hasDigit = RegExp(r'\d').hasMatch(raw);
  final hasSymbol = RegExp(r'[^A-Za-z0-9\s]').hasMatch(raw);
  final classes = [hasUpper, hasLower, hasDigit, hasSymbol].where((e) => e).length;

  if (raw.length >= 12 || words >= 3 || (raw.length >= 10 && classes >= 3)) {
    return const PasswordAssessment(strength: PasswordStrength.strong, isCommonPattern: false);
  }
  if (classes >= 2 || words >= 2 || raw.length >= 10) {
    return const PasswordAssessment(strength: PasswordStrength.fair, isCommonPattern: false);
  }
  return const PasswordAssessment(strength: PasswordStrength.weak, isCommonPattern: false);
}

/// Champ mot de passe interactif inspiré du style « fracture sur mot de passe faible »,
/// fidèle à la charte graphique « Urgences » (couleurs, typographie et courbes sans rebond).
class PasswordStrengthField extends StatefulWidget {
  const PasswordStrengthField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.created = false,
    this.breakTrigger = 0,
  });

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final bool created;

  /// Incrémenter pour déclencher la fracture de la ligne si l'utilisateur tente d'envoyer un mot de passe faible.
  final int breakTrigger;

  @override
  State<PasswordStrengthField> createState() => _PasswordStrengthFieldState();
}

class _PasswordStrengthFieldState extends State<PasswordStrengthField> with TickerProviderStateMixin {
  bool _hidden = true;
  bool _focused = false;
  late final FocusNode _focusNode;
  late final AnimationController _fractureController;
  late final AnimationController _shakeController;
  late final AnimationController _createdController;
  PasswordAssessment _assessment = const PasswordAssessment(strength: PasswordStrength.empty, isCommonPattern: false);

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode()..addListener(_handleFocus);
    _fractureController = AnimationController(vsync: this, duration: AppMotion.slow);
    _shakeController = AnimationController(vsync: this, duration: AppMotion.normal);
    _createdController = AnimationController(vsync: this, duration: AppMotion.normal);
    widget.controller.addListener(_handleTextChanged);
    _assessment = assessPassword(widget.controller.text);
    if (widget.created) _createdController.value = 1;
  }

  @override
  void didUpdateWidget(covariant PasswordStrengthField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChanged);
      widget.controller.addListener(_handleTextChanged);
      _assessment = assessPassword(widget.controller.text);
    }
    if (widget.breakTrigger != oldWidget.breakTrigger && !_assessment.isAcceptable) {
      _triggerBreak();
    }
    if (widget.created && !oldWidget.created) {
      _fractureController.reverse();
      _createdController.forward(from: 0);
    } else if (!widget.created && oldWidget.created) {
      _createdController.reverse();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleTextChanged);
    _focusNode
      ..removeListener(_handleFocus)
      ..dispose();
    _fractureController.dispose();
    _shakeController.dispose();
    _createdController.dispose();
    super.dispose();
  }

  void _handleFocus() {
    if (mounted) setState(() => _focused = _focusNode.hasFocus);
  }

  void _handleTextChanged() {
    final next = assessPassword(widget.controller.text);
    if (!mounted) return;
    setState(() => _assessment = next);

    if (next.strength == PasswordStrength.weak && next.isCommonPattern) {
      if (_fractureController.status != AnimationStatus.completed &&
          _fractureController.status != AnimationStatus.forward) {
        _triggerBreak();
      }
    } else if (next.isAcceptable || next.strength == PasswordStrength.empty) {
      if (_fractureController.value > 0) {
        _fractureController.animateTo(0, duration: AppMotion.normal, curve: AppMotion.standard);
      }
    }
  }

  void _triggerBreak() {
    _fractureController.animateTo(1, duration: AppMotion.slow, curve: AppMotion.standard);
    _shakeController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);

    final isBrokenState =
        _assessment.strength == PasswordStrength.weak || _assessment.strength == PasswordStrength.tooShort;

    final (accentColor, helperText) = switch (_assessment.strength) {
      PasswordStrength.empty => (c.inkMuted, l.authPasswordHintInitial),
      PasswordStrength.tooShort => (
        c.onDangerTint,
        l.authPasswordTooShortCount(widget.controller.text.length),
      ),
      PasswordStrength.weak => (
        c.onDangerTint,
        _assessment.isCommonPattern ? l.authPasswordCommonPattern : l.authPasswordWeakAddMore,
      ),
      PasswordStrength.fair => (c.warning, l.authPasswordFair),
      PasswordStrength.strong => (c.success, l.authPasswordStrong),
    };

    final activeBorderColor = widget.created
        ? c.success
        : isBrokenState && _fractureController.value > 0.1
        ? c.danger
        : _assessment.strength == PasswordStrength.strong
        ? c.success
        : _focused
        ? c.action
        : c.line;

    return AnimatedBuilder(
      animation: Listenable.merge([_fractureController, _shakeController, _createdController]),
      builder: (context, _) {
        final shakeOffset = math.sin(_shakeController.value * math.pi * 3) * (1 - _shakeController.value) * 6;
        final fracture = Curves.easeOutCubic.transform(_fractureController.value);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Transform.translate(
              offset: Offset(shakeOffset, 0),
              child: CustomPaint(
                foregroundPainter: _FractureBorderPainter(
                  fracture: fracture,
                  lineColor: activeBorderColor,
                  dotColor: c.danger,
                  radius: AppRadius.md,
                  strokeWidth: (_focused || widget.created || fracture > 0.05) ? 1.5 : 1.0,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: widget.controller,
                          focusNode: _focusNode,
                          obscureText: _hidden,
                          enabled: !widget.created,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          onFieldSubmitted: (_) => widget.onSubmitted(),
                          style: context.text.bodyLarge,
                          decoration: InputDecoration(
                            labelText: l.authPassword,
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                          ),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              _triggerBreak();
                              return l.authFieldRequired;
                            }
                            if (v.length < 8) {
                              _triggerBreak();
                              return l.authPasswordTooShort;
                            }
                            return null;
                          },
                        ),
                      ),
                      if (widget.created)
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpace.x3),
                          child: ScaleTransition(
                            scale: CurvedAnimation(parent: _createdController, curve: AppMotion.standard),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(color: c.success, shape: BoxShape.circle),
                              child: Icon(Icons.check_rounded, size: 18, color: c.onAction),
                            ),
                          ),
                        ),
                      IconButton(
                        onPressed: () => setState(() => _hidden = !_hidden),
                        icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(height: AppSpace.x2 + fracture * 8),
            _StrengthSegments(strength: _assessment.strength, created: widget.created),
            const SizedBox(height: AppSpace.x2),
            AnimatedSwitcher(
              duration: AppMotion.fast,
              child: Row(
                key: ValueKey('${_assessment.strength.name}-${_assessment.isCommonPattern}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      helperText,
                      style: context.text.bodySmall!.copyWith(color: accentColor),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StrengthSegments extends StatelessWidget {
  const _StrengthSegments({required this.strength, required this.created});

  final PasswordStrength strength;
  final bool created;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (activeCount, activeColor) = switch (strength) {
      PasswordStrength.empty => (0, c.surfaceSunken),
      PasswordStrength.tooShort => (1, c.danger),
      PasswordStrength.weak => (1, c.danger),
      PasswordStrength.fair => (2, c.warning),
      PasswordStrength.strong => (3, c.success),
    };

    final effectiveColor = created ? c.success : activeColor;
    final effectiveCount = created ? 3 : activeCount;

    return Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: AppSpace.x1),
          Expanded(
            child: AnimatedContainer(
              duration: AppMotion.normal,
              curve: AppMotion.standard,
              height: 3,
              decoration: BoxDecoration(
                color: i < effectiveCount ? effectiveColor : c.surfaceSunken,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Dessine la bordure du champ et la fracture en deux segments tombants lorsqu'un mot de passe faible casse la ligne.
class _FractureBorderPainter extends CustomPainter {
  const _FractureBorderPainter({
    required this.fracture,
    required this.lineColor,
    required this.dotColor,
    required this.radius,
    required this.strokeWidth,
  });

  final double fracture;
  final Color lineColor;
  final Color dotColor;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    if (fracture <= 0.01) {
      final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
      canvas.drawRRect(rrect, paint);
      return;
    }

    // Dessine le haut + côtés du cadre, puis la ligne inférieure brisée en 2 moitiés articulées
    final topPath = Path()
      ..moveTo(0, size.height - radius)
      ..lineTo(0, radius)
      ..arcToPoint(Offset(radius, 0), radius: Radius.circular(radius))
      ..lineTo(size.width - radius, 0)
      ..arcToPoint(Offset(size.width, radius), radius: Radius.circular(radius))
      ..lineTo(size.width, size.height - radius);
    canvas.drawPath(topPath, paint);

    final midX = size.width * 0.56;
    final leftDrop = 10.0 * fracture;
    final rightDrop = 13.0 * fracture;

    final leftBreak = Path()
      ..moveTo(0, size.height - radius)
      ..arcToPoint(Offset(radius, size.height), radius: Radius.circular(radius), clockwise: false)
      ..lineTo(midX - 4 * fracture, size.height + leftDrop);
    canvas.drawPath(leftBreak, paint);

    final rightBreak = Path()
      ..moveTo(size.width, size.height - radius)
      ..arcToPoint(Offset(size.width - radius, size.height), radius: Radius.circular(radius))
      ..lineTo(midX + 4 * fracture, size.height + rightDrop);
    canvas.drawPath(rightBreak, paint);

    // Petits éclats qui tombent sous la fracture (inspiré de l'animation de référence)
    final shardPaint = Paint()
      ..color = dotColor.withValues(alpha: (0.85 * fracture).clamp(0.0, 1.0))
      ..style = PaintingStyle.fill;
    const offsets = [-36.0, -22.0, -10.0, 4.0, 18.0, 32.0, 46.0];
    for (var i = 0; i < offsets.length; i++) {
      final dx = midX + offsets[i] * fracture;
      final dy = size.height + (4.0 + (i % 3) * 4.5) * fracture + (offsets[i].abs() * 0.08 * fracture);
      canvas.drawCircle(Offset(dx, dy), 1.6, shardPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _FractureBorderPainter oldDelegate) =>
      oldDelegate.fracture != fracture ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.dotColor != dotColor ||
      oldDelegate.strokeWidth != strokeWidth;
}
