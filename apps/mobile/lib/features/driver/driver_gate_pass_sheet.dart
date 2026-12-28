import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

String _fmtGateTimestamp(DateTime dt) {
  final wib = dt.toUtc().add(const Duration(hours: 7));
  return '${DateFormat('dd MMM, HH:mm').format(wib)} WIB';
}

/// Boarding-pass style bottom sheet displaying the Gate Pass QR for Pos Security.
/// Works identically for both Mobil Pool (`GP-BKG-...`) and Non-Pool Direksi (`GP-DRV-...`).
Future<void> showGatePassQrSheet(
  BuildContext context, {
  required String code,
  required String qrToken,
  required String title,
  required String subtitle,
  required String requesterName,
  required String destination,
  Uint8List? qrBytes,
  DateTime? gateCheckoutAt,
  String? gateCheckoutByName,
  bool isNonPool = false,
  Future<void> Function()? onRefresh,
}) {
  final checkedOut = gateCheckoutAt != null;
  final displayCode = qrToken.trim().isNotEmpty ? qrToken.trim() : code;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
    ),
    builder: (ctx) {
      bool refreshing = false;

      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                AppTokens.s3,
                AppTokens.s4,
                AppTokens.s4,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTokens.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: isNonPool
                                ? AppTokens.bookedSoft
                                : AppTokens.primarySoft,
                            borderRadius: BorderRadius.circular(AppTokens.rSm),
                          ),
                          child: Icon(
                            Icons.qr_code_2_rounded,
                            color: isNonPool
                                ? AppTokens.booked
                                : AppTokens.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: AppTokens.s2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isNonPool
                                    ? 'Gate Pass · Non-Pool Direksi'
                                    : 'Gate Pass · Mobil Pool',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textSecondary,
                                ),
                              ),
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppTokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s3),

                    // Live status chip: Waiting vs Sah Keluar Pool
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.s3,
                        vertical: AppTokens.s2,
                      ),
                      decoration: BoxDecoration(
                        color: checkedOut
                            ? AppTokens.availableSoft
                            : AppTokens.dueSoonSoft,
                        borderRadius: BorderRadius.circular(AppTokens.rMd),
                        border: Border.all(
                          color: checkedOut
                              ? AppTokens.available.withValues(alpha: 0.45)
                              : AppTokens.dueSoon.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            checkedOut
                                ? Icons.verified_rounded
                                : Icons.schedule_rounded,
                            size: 18,
                            color: checkedOut
                                ? AppTokens.available
                                : AppTokens.dueSoon,
                          ),
                          const SizedBox(width: AppTokens.s2),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  checkedOut
                                      ? 'SAH KELUAR POOL · ${_fmtGateTimestamp(gateCheckoutAt)}'
                                      : 'Menunggu Scan Pos Security',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: checkedOut
                                        ? AppTokens.available
                                        : AppTokens.textPrimary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                Text(
                                  checkedOut
                                      ? (gateCheckoutByName != null &&
                                              gateCheckoutByName.isNotEmpty
                                          ? 'Dikonfirmasi oleh: $gateCheckoutByName'
                                          : 'Jam mobil keluar pool sudah tercatat resmi.')
                                      : 'Tunjukkan QR ini ke petugas Pos Security untuk mencatat jam keluar pool.',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),

                    // Boarding-pass QR card
                    Container(
                      padding: const EdgeInsets.all(AppTokens.s4),
                      decoration: BoxDecoration(
                        color: AppTokens.surface,
                        borderRadius: BorderRadius.circular(AppTokens.rLg),
                        border: Border.all(color: AppTokens.border),
                      ),
                      child: Column(
                        children: [
                          if (qrBytes != null)
                            Container(
                              padding: const EdgeInsets.all(AppTokens.s2),
                              decoration: BoxDecoration(
                                color: AppTokens.surface,
                                borderRadius:
                                    BorderRadius.circular(AppTokens.rMd),
                                border: Border.all(color: AppTokens.border),
                              ),
                              child: Image.memory(
                                qrBytes,
                                width: 220,
                                height: 220,
                                fit: BoxFit.contain,
                              ),
                            )
                          else
                            Container(
                              width: 220,
                              height: 220,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTokens.subtle,
                                borderRadius:
                                    BorderRadius.circular(AppTokens.rMd),
                                border: Border.all(color: AppTokens.border),
                              ),
                              child: const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 56,
                                    color: AppTokens.textMuted,
                                  ),
                                  SizedBox(height: AppTokens.s2),
                                  Text(
                                    'Gambar QR belum tersedia.\nSebutkan kode di bawah ke Security.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppTokens.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: AppTokens.s3),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: SelectableText(
                                  displayCode,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                    color: AppTokens.primary,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppTokens.s1),
                              IconButton(
                                tooltip: 'Salin kode Gate Pass',
                                onPressed: () {
                                  Clipboard.setData(
                                    ClipboardData(text: displayCode),
                                  );
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Kode $displayCode disalin.',
                                      ),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                },
                                icon: const Icon(
                                  Icons.copy_rounded,
                                  size: 18,
                                  color: AppTokens.primary,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: AppTokens.s4),
                          _GateInfoRow(label: 'Kode Tugas', value: code),
                          const SizedBox(height: 6),
                          _GateInfoRow(label: 'Kendaraan', value: subtitle),
                          const SizedBox(height: 6),
                          _GateInfoRow(
                            label: 'Pejabat / Pemohon',
                            value: requesterName,
                          ),
                          const SizedBox(height: 6),
                          _GateInfoRow(label: 'Tujuan', value: destination),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    Row(
                      children: [
                        if (onRefresh != null) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: refreshing
                                  ? null
                                  : () async {
                                      setSheetState(() => refreshing = true);
                                      try {
                                        await onRefresh();
                                      } finally {
                                        if (ctx.mounted) {
                                          setSheetState(
                                            () => refreshing = false,
                                          );
                                          Navigator.of(ctx).pop();
                                        }
                                      }
                                    },
                              icon: refreshing
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.refresh_rounded, size: 17),
                              label: const Text('Segarkan Status'),
                            ),
                          ),
                          const SizedBox(width: AppTokens.s2),
                        ],
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            child: const Text('Tutup'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _GateInfoRow extends StatelessWidget {
  const _GateInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppTokens.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppTokens.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
