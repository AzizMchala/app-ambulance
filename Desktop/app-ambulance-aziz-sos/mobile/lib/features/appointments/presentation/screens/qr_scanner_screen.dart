import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/errors/failure_messages.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../shared/widgets/widgets.dart';
import '../../../auth/presentation/account_menu.dart';
import '../../domain/entities/verify_qr_result.dart';
import '../providers/appointment_providers.dart';

class QrScannerScreen extends ConsumerStatefulWidget {
  const QrScannerScreen({super.key, this.hospitalId});

  final int? hospitalId;

  @override
  ConsumerState<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends ConsumerState<QrScannerScreen> {
  final MobileScannerController _cameraController = MobileScannerController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _cameraController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final String? rawValue = barcodes.first.rawValue;
    if (rawValue == null || rawValue.trim().isEmpty) return;

    setState(() => _isProcessing = true);
    _cameraController.stop();

    final l = AppLocalizations.of(context);

    try {
      final repo = ref.read(appointmentRepositoryProvider);
      final result = await repo.verifyQrCode(
        token: rawValue.trim(),
        staffHospitalId: widget.hospitalId ?? 1,
      );

      if (mounted) {
        _showVerificationResultSheet(context, result);
      }
    } catch (e) {
      if (mounted) {
        final message = failureMessage(l, e is AppFailure ? e : UnexpectedFailure(e));
        _showErrorSheet(context, message);
      }
    }
  }

  void _showVerificationResultSheet(BuildContext context, VerifyQrResult result) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) {
        final c = context.colors;
        final l = AppLocalizations.of(context);

        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.all(AppSpace.x6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: c.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.x4),

                  Row(
                    children: [
                      IconBadge(
                        icon: result.checkedIn
                            ? Icons.check_circle_rounded
                            : Icons.verified_user_rounded,
                        background: result.checkedIn ? c.warningTint : c.successTint,
                        foreground: result.checkedIn ? c.warning : c.success,
                        size: 44,
                      ),
                      const SizedBox(width: AppSpace.x3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              result.checkedIn
                                  ? 'Pass Déjà Validé'
                                  : 'Rendez-vous Vérifié avec Succès',
                              style: context.text.titleMedium!.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Réf. #${result.id}',
                              style: context.text.bodySmall!.copyWith(color: c.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.x4),

                  if (result.checkedIn) ...[
                    AppCard(
                      color: c.warningTint,
                      child: Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: c.warning),
                          const SizedBox(width: AppSpace.x3),
                          Expanded(
                            child: Text(
                              'Ce rendez-vous a déjà fait l\'objet d\'un enregistrement d\'arrivée à l\'accueil.',
                              style: context.text.bodyMedium!.copyWith(color: c.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.x4),
                  ],

                  AppCard(
                    child: Column(
                      children: [
                        _DetailRow(label: 'Patient', value: result.patientName),
                        const Divider(),
                        _DetailRow(label: 'Établissement', value: result.hospitalName),
                        const Divider(),
                        _DetailRow(label: 'Service', value: result.department),
                        const Divider(),
                        _DetailRow(
                          label: 'Date & Créneau',
                          value: '${Formatters.date(result.appointmentDate)} (${result.timeSlot})',
                        ),
                        const Divider(),
                        _DetailRow(label: 'Motif', value: result.reason),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.x6),

                  if (!result.checkedIn)
                    AppButton(
                      label: 'Valider l\'arrivée (Check-in)',
                      onPressed: () async {
                        try {
                          final repo = ref.read(appointmentRepositoryProvider);
                          await repo.checkInAppointment(
                            appointmentId: result.id,
                            staffHospitalId: widget.hospitalId ?? 1,
                          );
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Arrivée du patient enregistrée avec succès !'),
                                backgroundColor: Colors.green,
                              ),
                            );
                          }
                        } catch (e) {
                          if (sheetContext.mounted) {
                            Navigator.of(sheetContext).pop();
                            final msg = failureMessage(l, e is AppFailure ? e : UnexpectedFailure(e));
                            _showErrorSheet(context, msg);
                          }
                        }
                      },
                    )
                  else
                    AppButton(
                      label: 'Fermer',
                      variant: AppButtonVariant.secondary,
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      setState(() => _isProcessing = false);
      _cameraController.start();
    });
  }

  void _showErrorSheet(BuildContext context, String message) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      builder: (sheetContext) {
        final c = context.colors;
        return Padding(
          padding: const EdgeInsets.all(AppSpace.x6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconBadge(
                icon: Icons.error_outline_rounded,
                background: c.dangerTint,
                foreground: c.danger,
                size: 56,
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                'Vérification échouée',
                style: context.text.titleMedium!.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: AppSpace.x2),
              Text(
                message,
                style: context.text.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.x6),
              AppButton(
                label: 'Réessayer',
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      setState(() => _isProcessing = false);
      _cameraController.start();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Pass QR Rendez-vous'),
        actions: const [
          AccountMenuButton(),
          SizedBox(width: AppSpace.x2),
        ],
      ),
      body: Stack(
        alignment: Alignment.center,
        children: [
          MobileScanner(
            controller: _cameraController,
            onDetect: _onDetect,
          ),

          // Overlay viseur QR
          Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              border: Border.all(color: context.colors.action, width: 3),
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
          ),

          Positioned(
            bottom: 40,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.x4, vertical: AppSpace.x2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: const Text(
                'Placez le Pass QR du patient dans le cadre',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: context.text.bodySmall!.copyWith(color: context.colors.inkMuted)),
          Expanded(
            child: Text(
              value,
              style: context.text.bodySmall!.copyWith(fontWeight: FontWeight.bold),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
