import 'package:flutter/material.dart';

import '../../../../core/theme/widgets.dart';
import '../../../../l10n/app_localizations.dart';

class CompletionBanner extends StatelessWidget {
  const CompletionBanner({super.key, required this.percent, required this.onAction});

  final int percent;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l = AppLocalizations.of(context);
    final complete = percent >= 100;

    return AppCard(
      onTap: complete ? null : onAction,
      padding: const EdgeInsets.all(AppSpace.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBadge(
                icon: complete ? Icons.verified_rounded : Icons.assignment_outlined,
                background: complete ? c.successTint : c.actionTint,
                foreground: complete ? c.success : c.onActionTint,
                size: 38,
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.profileCompletionLabel(percent), style: context.text.titleSmall),
                    if (!complete) ...[
                      const SizedBox(height: 2),
                      Text(l.profileCompletionHint, style: context.text.bodySmall),
                    ],
                  ],
                ),
              ),
              if (!complete) Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
            ],
          ),
          const SizedBox(height: AppSpace.x3),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: (percent / 100).clamp(0.0, 1.0)),
              duration: AppMotion.slow,
              curve: AppMotion.standard,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 7,
                backgroundColor: c.surfaceSunken,
                color: complete ? c.success : c.action,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
