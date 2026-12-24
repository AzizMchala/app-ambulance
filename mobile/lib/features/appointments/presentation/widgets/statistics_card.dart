import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../shared/widgets/app_card.dart';

class StatisticsCard extends StatelessWidget {
  const StatisticsCard({
    super.key,
    required this.title,
    required this.count,
    required this.icon,
    required this.background,
    required this.foreground,
    this.subtitle,
  });

  final String title;
  final String count;
  final IconData icon;
  final Color background;
  final Color foreground;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: context.text.labelSmall!.copyWith(
                    color: context.colors.inkMuted,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpace.x1),
              IconBadge(
                icon: icon,
                background: background,
                foreground: foreground,
                size: 34,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x2),
          Text(
            count,
            style: context.text.headlineLarge!.copyWith(
              fontWeight: FontWeight.bold,
              fontSize: 28,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpace.x1),
            Text(
              subtitle!,
              style: context.text.bodySmall!.copyWith(
                color: foreground,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
