import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_tokens.dart';
import 'content_frame.dart';

/// En-tête commun des modules : dégradé pêche du logo, titre, phrase d'aide et actions.
class ModuleHeader extends StatelessWidget {
  const ModuleHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.actions = const [],
    this.bottom,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final List<Widget> actions;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.headerGradient(Theme.of(context).brightness),
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14 + MediaQuery.paddingOf(context).top, 12, 18),
      child: ContentFrame(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (eyebrow != null)
                        Text(eyebrow!, style: context.text.labelMedium!.copyWith(color: c.onActionTint)),
                      Semantics(header: true, child: Text(title, style: context.text.headlineMedium)),
                    ],
                  ),
                ),
                ...actions,
              ],
            ),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.x1, right: AppSpace.x2),
                child: Text(subtitle!, style: context.text.bodyMedium!.copyWith(color: c.inkSoft)),
              ),
            if (bottom != null)
              Padding(padding: const EdgeInsets.only(top: AppSpace.x4, right: AppSpace.x2), child: bottom!),
          ],
        ),
      ),
    );
  }
}

/// Sélecteur à segments, dans le style de la fiche patient.
class SegmentBar extends StatelessWidget {
  const SegmentBar({super.key, required this.labels, required this.selected, required this.onSelected, this.badges});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  /// Compteurs facultatifs, un par segment (0 ou `null` : pas de pastille).
  final List<int?>? badges;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.x1),
      decoration: BoxDecoration(color: c.surfaceSunken, borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelected(i),
                  child: AnimatedContainer(
                    duration: AppMotion.fast,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? c.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      boxShadow: i == selected ? c.shadowCard : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            label,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelMedium!.copyWith(
                              fontWeight: FontWeight.w600,
                              color: i == selected ? c.ink : c.inkSoft,
                            ),
                          ),
                        ),
                        if ((badges?[i] ?? 0) > 0)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                            decoration: BoxDecoration(
                              color: c.action,
                              borderRadius: BorderRadius.circular(AppRadius.full),
                            ),
                            child: Text(
                              '${badges![i]}',
                              style: context.text.labelSmall!.copyWith(color: c.onAction, letterSpacing: 0),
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
    );
  }
}
