import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/status_pill.dart';
import '../../domain/entities/app_notification.dart';

class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.colors;
    final toneColors = statusToneColors(context, notification.type.tone);

    return AppCard(
      onTap: onTap,
      color: notification.isRead ? c.surface : c.actionTint.withValues(alpha: 0.15),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Indicator non lu
          if (!notification.isRead)
            Container(
              margin: const EdgeInsets.only(top: AppSpace.x2, right: AppSpace.x2),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: c.action,
                shape: BoxShape.circle,
              ),
            ),

          IconBadge(
            icon: notification.type.icon,
            background: toneColors.background,
            foreground: toneColors.foreground,
            size: 38,
          ),
          const SizedBox(width: AppSpace.x2),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        notification.title,
                        style: context.text.titleSmall!.copyWith(
                          fontWeight: notification.isRead ? FontWeight.w500 : FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: AppSpace.x2),
                    Flexible(
                      flex: 2,
                      child: Text(
                        Formatters.relative(l, notification.createdAt),
                        style: context.text.bodySmall!.copyWith(
                          color: c.inkMuted,
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x1),
                Text(
                  notification.message,
                  style: context.text.bodyMedium!.copyWith(
                    color: notification.isRead ? c.inkSoft : c.ink,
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
