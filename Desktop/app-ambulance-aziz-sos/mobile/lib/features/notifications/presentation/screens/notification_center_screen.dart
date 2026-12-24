import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phosphor_icons/phosphor_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/models/page_result.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../appointments/presentation/appointments_paths.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../domain/entities/app_notification.dart';
import '../providers/notification_providers.dart';
import '../widgets/notification_tile.dart';

class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends ConsumerState<NotificationCenterScreen> {
  bool _onlyUnread = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final notificationsAsync = ref.watch(notificationListControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Centre de notifications'),
        actions: const [
          AccountMenuButton(),
          SizedBox(width: AppSpace.x2),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await ref.read(notificationListControllerProvider.notifier).refresh();
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.x10),
            children: [
              ContentFrame(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpace.x2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Vos notifications',
                                style: context.text.headlineLarge,
                              ),
                              const SizedBox(height: AppSpace.x1),
                              Text(
                                'Suivez les décisions des hôpitaux et les rappels de rendez-vous.',
                                style: context.text.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            ref.read(notificationListControllerProvider.notifier).markAllAsRead();
                          },
                          icon: const Icon(Icons.done_all_rounded, size: 18),
                          label: const Text('Tout lire'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpace.x4),

                    // Filtres : Toutes / Non lues
                    Row(
                      children: [
                        FilterChip(
                          label: const Text('Toutes'),
                          selected: !_onlyUnread,
                          onSelected: (_) => setState(() => _onlyUnread = false),
                          showCheckmark: false,
                        ),
                        const SizedBox(width: AppSpace.x2),
                        FilterChip(
                          label: const Text('Non lues'),
                          selected: _onlyUnread,
                          onSelected: (_) => setState(() => _onlyUnread = true),
                          showCheckmark: false,
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpace.x4),

                    switch (notificationsAsync) {
                      AsyncData<PageResult<AppNotification>>(:final value) =>
                        _buildList(context, ref, value.items),
                      AsyncError(:final error) => ErrorView(
                          message: failureMessage(
                            l,
                            error is AppFailure ? error : UnexpectedFailure(error),
                          ),
                          onRetry: () => ref
                              .read(notificationListControllerProvider.notifier)
                              .refresh(),
                        ),
                      _ => const Padding(
                          padding: EdgeInsets.all(AppSpace.x10),
                          child: LoadingView(label: 'Chargement des notifications…'),
                        ),
                    },
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, WidgetRef ref, List<AppNotification> items) {
    final filtered = _onlyUnread ? items.where((n) => !n.isRead).toList() : items;

    if (filtered.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x8),
        child: Column(
          children: [
            IconBadge(
              icon: PhosphorIconsLight.bellSlash,
              background: context.colors.surfaceSunken,
              foreground: context.colors.inkMuted,
              size: 56,
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Aucune notification',
              style: context.text.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpace.x2),
            Text(
              _onlyUnread
                  ? 'Vous n\'avez aucune notification non lue.'
                  : 'Vous n\'avez reçu aucune notification pour le moment.',
              style: context.text.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      children: filtered.map((notification) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.x3),
          child: NotificationTile(
            notification: notification,
            onTap: () {
              ref
                  .read(notificationListControllerProvider.notifier)
                  .markAsRead(notification.id);

              if (notification.appointmentId != null) {
                context.push(AppointmentsPaths.detail(notification.appointmentId!));
              }
            },
          ),
        );
      }).toList(),
    );
  }
}
