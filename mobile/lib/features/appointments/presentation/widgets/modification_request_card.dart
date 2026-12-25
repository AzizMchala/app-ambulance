import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/theme/app_card.dart';
import '../../../../core/theme/status_pill.dart';
import '../../domain/entities/appointment_modification_request.dart';

class ModificationRequestCard extends StatelessWidget {
  const ModificationRequestCard({
    super.key,
    required this.request,
    this.onTap,
    this.onReview,
    this.isHospitalView = false,
  });

  final AppointmentModificationRequest request;
  final VoidCallback? onTap;
  final VoidCallback? onReview;
  final bool isHospitalView;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final toneColors = statusToneColors(context, request.status.tone);

    final oldDateStr = Formatters.date(request.oldDate);
    final newDateStr = Formatters.date(request.newDate);

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // En-tête : Hôpital + Statut (Orange=En attente, Vert=Approuvée, Rouge=Refusée)
          Row(
            children: [
              IconBadge(
                icon: request.status.icon,
                background: toneColors.background,
                foreground: toneColors.foreground,
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isHospitalView ? request.patientName ?? request.hospitalName : request.hospitalName,
                      style: context.text.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Demande n° ${request.id}',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: request.status.label,
                tone: request.status.tone,
              ),
            ],
          ),

          const SizedBox(height: AppSpace.x4),

          // Comparaison Origine vs Demandé
          Container(
            padding: const EdgeInsets.all(AppSpace.x3),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _ComparisonCol(
                        title: 'ACTUEL',
                        date: oldDateStr,
                        slot: request.oldTimeSlot,
                        color: c.inkMuted,
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, size: 20, color: c.action),
                    Expanded(
                      child: _ComparisonCol(
                        title: 'DEMANDÉ',
                        date: newDateStr,
                        slot: request.newTimeSlot,
                        color: c.action,
                        isBold: true,
                      ),
                    ),
                  ],
                ),
                if (request.newReason != request.oldReason) ...[
                  const Divider(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nouveau motif : ',
                        style: context.text.labelSmall!.copyWith(color: c.inkMuted),
                      ),
                      Expanded(
                        child: Text(
                          request.newReason,
                          style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          if (request.patientMessage != null && request.patientMessage!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.chat_bubble_outline_rounded, size: 16, color: c.inkSoft),
                const SizedBox(width: AppSpace.x2),
                Expanded(
                  child: Text(
                    'Note du patient : "${request.patientMessage}"',
                    style: context.text.bodySmall!.copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
              ],
            ),
          ],

          if (request.hospitalResponse != null && request.hospitalResponse!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x3),
            Container(
              padding: const EdgeInsets.all(AppSpace.x3),
              decoration: BoxDecoration(
                color: toneColors.background,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Icon(Icons.medical_services_outlined, size: 18, color: toneColors.foreground),
                  const SizedBox(width: AppSpace.x2),
                  Expanded(
                    child: Text(
                      'Réponse hôpital : ${request.hospitalResponse}',
                      style: context.text.bodyMedium!.copyWith(
                        color: toneColors.foreground,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (isHospitalView && request.status.isPending && onReview != null) ...[
            const SizedBox(height: AppSpace.x4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                ElevatedButton.icon(
                  onPressed: onReview,
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: const Text('Traiter la demande'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.action,
                    foregroundColor: c.onAction,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ComparisonCol extends StatelessWidget {
  const _ComparisonCol({
    required this.title,
    required this.date,
    required this.slot,
    required this.color,
    this.isBold = false,
  });

  final String title;
  final String date;
  final String slot;
  final Color color;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(title, style: context.text.labelSmall!.copyWith(color: color)),
        const SizedBox(height: 2),
        Text(
          date,
          style: context.text.bodyMedium!.copyWith(
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            color: color,
          ),
          textAlign: TextAlign.center,
        ),
        Text(
          slot,
          style: context.text.bodySmall!.copyWith(color: color),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
