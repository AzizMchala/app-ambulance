import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../domain/entities/appointment_modification_request.dart';

class ReviewModificationSheet extends StatefulWidget {
  const ReviewModificationSheet({
    super.key,
    required this.request,
    required this.onConfirm,
  });

  final AppointmentModificationRequest request;
  final Future<void> Function(bool approved, String? responseMessage) onConfirm;

  static Future<void> show(
    BuildContext context, {
    required AppointmentModificationRequest request,
    required Future<void> Function(bool approved, String? responseMessage) onConfirm,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ReviewModificationSheet(
        request: request,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  State<ReviewModificationSheet> createState() => _ReviewModificationSheetState();
}

class _ReviewModificationSheetState extends State<ReviewModificationSheet> {
  final _responseController = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _responseController.dispose();
    super.dispose();
  }

  Future<void> _handleDecision(bool approved) async {
    setState(() => _loading = true);
    try {
      await widget.onConfirm(
        approved,
        _responseController.text.trim().isEmpty
            ? null
            : _responseController.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.only(
        left: AppSpace.x5,
        right: AppSpace.x5,
        top: AppSpace.x4,
        bottom: viewInsets.bottom + AppSpace.x6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Décision sur la demande #${widget.request.id}',
            style: context.text.headlineSmall,
          ),
          const SizedBox(height: AppSpace.x2),
          Text(
            'L\'approbation mettra à jour la date et le créneau du rendez-vous d\'origine. Le refus maintiendra le rendez-vous initial.',
            style: context.text.bodyMedium,
          ),
          const SizedBox(height: AppSpace.x5),

          TextField(
            controller: _responseController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Message ou raison (Facultatif)',
              hintText: 'Ex. "Créneau validé", "Indisponible à cette heure-là"...',
            ),
          ),

          const SizedBox(height: AppSpace.x6),

          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Refuser',
                  variant: AppButtonVariant.danger,
                  loading: _loading,
                  onPressed: _loading ? null : () => _handleDecision(false),
                ),
              ),
              const SizedBox(width: AppSpace.x3),
              Expanded(
                child: AppButton(
                  label: 'Approuver',
                  variant: AppButtonVariant.primary,
                  loading: _loading,
                  onPressed: _loading ? null : () => _handleDecision(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
