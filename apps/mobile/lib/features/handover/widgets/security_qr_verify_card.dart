import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/models/document_verify_model.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/pool_station_api.dart';
import '../../../core/state/session_provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/qr_scanner_sheet.dart';

class _ScanHistoryEntry {
  const _ScanHistoryEntry({
    required this.token,
    required this.valid,
    required this.plateOrCode,
  });

  final String token;
  final bool valid;
  final String plateOrCode;
}

class SecurityQrVerifyCard extends ConsumerStatefulWidget {
  const SecurityQrVerifyCard({
    super.key,
    required this.onVerifiedBooking,
  });

  final ValueChanged<DocumentVerifyModel> onVerifiedBooking;

  @override
  ConsumerState<SecurityQrVerifyCard> createState() =>
      _SecurityQrVerifyCardState();
}

class _SecurityQrVerifyCardState extends ConsumerState<SecurityQrVerifyCard> {
  final _tokenCtrl = TextEditingController();
  bool _verifying = false;
  String? _errorMsg;
  DocumentVerifyModel? _result;
  final List<_ScanHistoryEntry> _history = <_ScanHistoryEntry>[];

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _openScanner() async {
    final scanned = await QrScannerSheet.show(
      context,
      initialValue: _tokenCtrl.text,
    );
    if (scanned != null && scanned.trim().isNotEmpty) {
      _tokenCtrl.text = scanned.trim();
      await _verify(scanned.trim());
    }
  }

  Future<void> _verify([String? overrideToken]) async {
    final raw = (overrideToken ?? _tokenCtrl.text).trim();
    if (raw.isEmpty) {
      setState(() {
        _errorMsg = 'Pindai QR Gate Pass atau masukkan kode booking.';
      });
      return;
    }

    setState(() {
      _verifying = true;
      _errorMsg = null;
    });

    try {
      final res = await ref
          .read(poolStationApiProvider)
          .verifyBookingDocumentQr(raw);
      if (!mounted) return;
      setState(() {
        _result = res;
        _history.removeWhere((e) => e.token == raw);
        _history.insert(
          0,
          _ScanHistoryEntry(
            token: raw,
            valid: res.valid,
            plateOrCode: res.plateNumber.isNotEmpty
                ? '${res.plateNumber} · ${res.bookingCode}'
                : (res.bookingCode.isNotEmpty ? res.bookingCode : raw),
          ),
        );
        if (_history.length > 5) {
          _history.removeRange(5, _history.length);
        }
      });

      if (res.valid && res.bookingId.isNotEmpty) {
        widget.onVerifiedBooking(res);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _result = null;
        _errorMsg = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _result = null;
        _errorMsg = 'Gagal memverifikasi QR cetakan: $e';
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _reset() {
    _tokenCtrl.clear();
    setState(() {
      _result = null;
      _errorMsg = null;
    });
  }

  (String title, String subtitle) _verdictCopy(DocumentVerifyModel res) {
    switch (res.reason) {
      case 'VALID_FOR_CHECKOUT':
        return (
          'SAH — IZINKAN KELUAR POOL',
          'Booking APPROVED. Cocokkan kunci, STNK, kartu e-toll, lalu lanjutkan Check-Out di bawah.',
        );
      case 'ACTIVE_IN_USE_FOR_CHECKIN':
        return (
          'AKTIF — SIAP CHECK-IN',
          'Unit berstatus CHECKED_OUT. Form Check-In di bawah otomatis memilih tiket ini.',
        );
      case 'TOKEN_NOT_FOUND':
        return (
          'DITOLAK — QR TIDAK TERDAFTAR',
          'Token tidak ditemukan pada tenant ini. Pastikan cetakan resmi dari Pool Station.',
        );
      default:
        return (
          'DITOLAK — STATUS ${res.status.isNotEmpty ? res.status : "TIDAK VALID"}',
          'Cetakan ini tidak berlaku lagi (kemungkinan dibatalkan, auto-released, atau selesai).',
        );
    }
  }

  String _formatEnd(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd/MM/yyyy HH:mm').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final allowed = session.role == AppRole.security ||
        session.role == AppRole.adminGa ||
        session.isSuperAdmin;
    if (!allowed) {
      return const SizedBox.shrink();
    }

    final res = _result;
    final verdict = res != null ? _verdictCopy(res) : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.s4),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(AppTokens.rSm),
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    size: 20,
                    color: AppTokens.primary,
                  ),
                ),
                const SizedBox(width: AppTokens.s3),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Verifikasi QR Cetakan — Pos Security',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.textPrimary,
                        ),
                      ),
                      Text(
                        'Scan Gate Pass / Surat Jalan fisik (Auto-Sync form)',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (res != null || _tokenCtrl.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Reset scan',
                    onPressed: _reset,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      size: 18,
                      color: AppTokens.textSecondary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppTokens.s3),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tokenCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _verify(),
                    decoration: const InputDecoration(
                      labelText: 'QR Token / Kode Booking',
                      hintText: 'Contoh: BKG-20261224-0001',
                      prefixIcon: Icon(
                        Icons.qr_code_2_rounded,
                        size: 20,
                        color: AppTokens.textMuted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(AppTokens.rSm),
                    border: Border.all(
                      color: AppTokens.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: IconButton(
                    onPressed: _verifying ? null : _openScanner,
                    tooltip: 'Scan QR Gate Pass',
                    icon: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppTokens.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.s2),
            FilledButton.icon(
              onPressed: _verifying ? null : () => _verify(),
              icon: _verifying
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppTokens.surface,
                      ),
                    )
                  : const Icon(Icons.verified_outlined, size: 18),
              label: Text(
                _verifying ? 'Memverifikasi...' : 'Verifikasi Gerbang',
              ),
            ),

            if (_errorMsg != null) ...[
              const SizedBox(height: AppTokens.s3),
              Container(
                padding: const EdgeInsets.all(AppTokens.s3),
                decoration: BoxDecoration(
                  color: AppTokens.overdueSoft,
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                  border: Border.all(
                    color: AppTokens.overdue.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _errorMsg!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTokens.overdue,
                  ),
                ),
              ),
            ],

            if (res != null && verdict != null) ...[
              const SizedBox(height: AppTokens.s3),
              Container(
                padding: const EdgeInsets.all(AppTokens.s3),
                decoration: BoxDecoration(
                  color: res.valid
                      ? AppTokens.availableSoft
                      : AppTokens.overdueSoft,
                  borderRadius: BorderRadius.circular(AppTokens.rMd),
                  border: Border.all(
                    color: (res.valid ? AppTokens.available : AppTokens.overdue)
                        .withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          res.valid
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 20,
                          color: res.valid
                              ? AppTokens.available
                              : AppTokens.overdue,
                        ),
                        const SizedBox(width: AppTokens.s2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                verdict.$1,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: res.valid
                                      ? AppTokens.available
                                      : AppTokens.overdue,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                verdict.$2,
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
                    if (res.bookingCode.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: AppTokens.s2),
                        child: Divider(),
                      ),
                      _InfoLine(
                        label: 'Plat / Kode',
                        value:
                            '${res.plateNumber.isNotEmpty ? res.plateNumber : "-"} · ${res.bookingCode}',
                        bold: true,
                      ),
                      _InfoLine(
                        label: 'Pengemudi',
                        value:
                            '${res.driverName.isNotEmpty ? res.driverName : "-"} (${res.driverMode})',
                      ),
                      _InfoLine(
                        label: 'Tujuan',
                        value:
                            res.destination.isNotEmpty ? res.destination : '-',
                      ),
                                            _InfoLine(
                        label: 'Est. Kembali',
                        value: _formatEnd(res.plannedEndTime),
                      ),
                      if (res.valid && res.bookingId.isNotEmpty) ...[
                        const SizedBox(height: AppTokens.s2),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => context.push(
                                '/bookings/${res.bookingId}/document?type=GATE_PASS',
                              ),
                              icon: const Icon(
                                Icons.picture_as_pdf_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'Gate Pass PDF',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => context.push(
                                '/bookings/${res.bookingId}/document?type=SURAT_JALAN',
                              ),
                              icon: const Icon(
                                Icons.description_outlined,
                                size: 15,
                              ),
                              label: const Text(
                                'Surat Jalan PDF',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                    if (res.valid && res.driverMode == 'EXTERNAL_DRIVER') ...[
                      const SizedBox(height: AppTokens.s2),
                      Container(
                        padding: const EdgeInsets.all(AppTokens.s2),
                        decoration: BoxDecoration(
                          color: AppTokens.dueSoonSoft,
                          borderRadius: BorderRadius.circular(AppTokens.rSm),
                          border: Border.all(
                            color: AppTokens.dueSoon.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: AppTokens.dueSoon,
                            ),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Pengemudi Eksternal: wajib cocokkan KTP & SIM asli serta Waiver fisik.',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            if (_history.isNotEmpty) ...[
              const SizedBox(height: AppTokens.s3),
              const Text(
                'Riwayat Scan Shift Ini',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final item in _history)
                    ActionChip(
                      avatar: Icon(
                        item.valid
                            ? Icons.check_circle_rounded
                            : Icons.cancel_rounded,
                        size: 15,
                        color: item.valid
                            ? AppTokens.available
                            : AppTokens.overdue,
                      ),
                      label: Text(
                        item.plateOrCode,
                        style: const TextStyle(
                          fontSize: 11,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      onPressed: () {
                        _tokenCtrl.text = item.token;
                        _verify(item.token);
                      },
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 84,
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
              style: TextStyle(
                fontSize: 12,
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: AppTokens.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
