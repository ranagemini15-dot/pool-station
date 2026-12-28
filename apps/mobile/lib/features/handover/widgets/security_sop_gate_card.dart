import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/models/sop_workflow_models.dart';
import '../../../core/network/api_error.dart';
import '../../../core/network/pool_station_api.dart';
import '../../../core/state/session_provider.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/qr_scanner_sheet.dart';

class SecuritySopGateCard extends ConsumerStatefulWidget {
  const SecuritySopGateCard({super.key, this.onCompletedAction});

  final VoidCallback? onCompletedAction;

  @override
  ConsumerState<SecuritySopGateCard> createState() =>
      _SecuritySopGateCardState();
}

class _SecuritySopGateCardState extends ConsumerState<SecuritySopGateCard> {
  int _tabIdx = 0; // 0: Keluar+Kunci, 1: Masuk QR Mobil, 2: Terima Kunci
  final _outQrCtrl = TextEditingController();
  final _inVehQrCtrl = TextEditingController();
  bool _keysHandedOver = true;
  bool _busy = false;
  String? _statusMsg;
  bool _isError = false;
  List<SopWorkflowModel> _keyQueue = const [];

  @override
  void initState() {
    super.initState();
    _loadKeyQueue();
  }

  @override
  void dispose() {
    _outQrCtrl.dispose();
    _inVehQrCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadKeyQueue() async {
    try {
      final api = ref.read(poolStationApiProvider);
      final bookings = await api.getBookings(status: 'CHECKED_OUT');
      final list = <SopWorkflowModel>[];
      for (final b in bookings) {
        try {
          list.add(await api.getSopBookingWorkflow(b.id));
        } catch (_) {}
      }
      list.sort((a, b) {
        final ar = a.gateReturnedAt != null ? 0 : 1;
        final br = b.gateReturnedAt != null ? 0 : 1;
        return ar.compareTo(br);
      });
      if (!mounted) return;
      setState(() => _keyQueue = list);
    } catch (_) {
      // silent
    }
  }

  Future<void> _scanOutQr() async {
    final res = await QrScannerSheet.show(
      context,
      initialValue: _outQrCtrl.text,
    );
    if (res != null && res.trim().isNotEmpty) {
      setState(() => _outQrCtrl.text = res.trim());
    }
  }

  Future<void> _scanInVehicleQr() async {
    final res = await QrScannerSheet.show(
      context,
      initialValue: _inVehQrCtrl.text,
    );
    if (res != null && res.trim().isNotEmpty) {
      setState(() => _inVehQrCtrl.text = res.trim());
      await _submitGateReturn();
    }
  }

  Future<void> _submitGateCheckout() async {
    final token = _outQrCtrl.text.trim();
    if (token.isEmpty) return;
    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      final wf = await ref.read(poolStationApiProvider).gateConfirmCheckout(
            qrToken: token,
            keysHandedOver: _keysHandedOver,
          );
      if (!mounted) return;
      _outQrCtrl.clear();
      String outTimeLabel = 'baru saja';
      if (wf.gateCheckoutAt != null) {
        final wib = wf.gateCheckoutAt!.toUtc().add(const Duration(hours: 7));
        final hh = wib.hour.toString().padLeft(2, '0');
        final mm = wib.minute.toString().padLeft(2, '0');
        outTimeLabel = '$hh:$mm WIB';
      }
      setState(() {
        _statusMsg =
            'SAH KELUAR — ${wf.plateNumber} (${wf.bookingCode}) · Jam Keluar Pool: $outTimeLabel.';
        _isError = false;
      });
      await _loadKeyQueue();
      widget.onCompletedAction?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMsg = e.message;
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submitGateReturn() async {
    final code = _inVehQrCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _busy = true;
      _statusMsg = null;
      _isError = false;
    });
    try {
      final wf = await ref.read(poolStationApiProvider).gateScanReturn(
            vehicleQrCode: code,
          );
      if (!mounted) return;
      _inVehQrCtrl.clear();
      setState(() {
        _statusMsg =
            'MASUK GERBANG — ${wf.plateNumber} (${wf.bookingCode}). GPS supir berhenti; arahkan parkir & serah kunci di Tab 3.';
        _isError = false;
      });
      await _loadKeyQueue();
      widget.onCompletedAction?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMsg = e.message;
        _isError = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmKeyDialog(SopWorkflowModel wf) async {
    bool chkKey = true;
    bool chkStnk = true;
    bool chkEtoll = true;
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            'Terima Kunci — ${wf.plateNumber}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: AppTokens.primary,
                title: const Text('Kunci Utama diterima *', style: TextStyle(fontSize: 12)),
                value: chkKey,
                onChanged: (v) => setDlg(() => chkKey = v ?? false),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: AppTokens.primary,
                title: const Text('STNK Asli diterima *', style: TextStyle(fontSize: 12)),
                value: chkStnk,
                onChanged: (v) => setDlg(() => chkStnk = v ?? false),
              ),
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                activeColor: AppTokens.primary,
                title: const Text('Kartu E-Toll diterima', style: TextStyle(fontSize: 12)),
                value: chkEtoll,
                onChanged: (v) => setDlg(() => chkEtoll = v ?? false),
              ),
              TextField(
                controller: notesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Pos Security (Opsional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Selesai (COMPLETED)'),
            ),
          ],
        ),
      ),
    );
    final notes = notesCtrl.text.trim();
    notesCtrl.dispose();

    if (ok == true) {
      setState(() {
        _busy = true;
        _statusMsg = null;
        _isError = false;
      });
      try {
        final done = await ref.read(poolStationApiProvider).confirmSopKeyReturn(
              bookingId: wf.bookingId,
              keysReceived: chkKey,
              stnkReceived: chkStnk,
              etollReceived: chkEtoll,
              notes: notes,
            );
        if (!mounted) return;
        setState(() {
          _statusMsg =
              'SELESAI (COMPLETED) — Kunci ${done.plateNumber} masuk Lemari Pos Security & unit kembali AVAILABLE.';
          _isError = false;
        });
        await _loadKeyQueue();
        widget.onCompletedAction?.call();
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _statusMsg = e.message;
          _isError = true;
        });
      } finally {
        if (mounted) setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    final allowed = role == AppRole.security ||
        role == AppRole.adminGa ||
        role == AppRole.superAdmin;
    if (!allowed) return const SizedBox.shrink();

    final waitingKeys = _keyQueue.where((w) => w.gateReturnedAt != null).length;

    return AppCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.shield_outlined, color: AppTokens.primary, size: 18),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Pos Security SOP v2.7 (Gerbang & Kunci)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.textPrimary,
                  ),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: _loadKeyQueue,
                icon: const Icon(Icons.refresh_rounded, size: 18, color: AppTokens.primary),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s2),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: const Text('1. Keluar + Kunci', style: TextStyle(fontSize: 11)),
                selected: _tabIdx == 0,
                onSelected: (_) => setState(() => _tabIdx = 0),
              ),
              ChoiceChip(
                label: const Text('2. Masuk (QR Mobil)', style: TextStyle(fontSize: 11)),
                selected: _tabIdx == 1,
                onSelected: (_) => setState(() => _tabIdx = 1),
              ),
              ChoiceChip(
                label: Text(
                  '3. Terima Kunci${waitingKeys > 0 ? " ($waitingKeys)" : ""}',
                  style: const TextStyle(fontSize: 11),
                ),
                selected: _tabIdx == 2,
                onSelected: (_) {
                  setState(() => _tabIdx = 2);
                  _loadKeyQueue();
                },
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s3),

          if (_tabIdx == 0) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _outQrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'QR Gate Pass / Kode Tugas',
                      hintText: 'GP-BKG-... / GP-DRV-...',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  onPressed: _scanOutQr,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                ),
              ],
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              activeColor: AppTokens.primary,
              value: _keysHandedOver,
              onChanged: (v) => setState(() => _keysHandedOver = v ?? false),
              title: const Text(
                'Kunci, STNK & E-Toll dari Pos Security sudah diserahkan',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : _submitGateCheckout,
              icon: const Icon(Icons.logout_rounded, size: 16),
              label: Text(_busy ? 'Memproses...' : 'Konfirmasi Keluar (CHECKED_OUT)'),
            ),
          ] else if (_tabIdx == 1) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inVehQrCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Stiker QR Mobil / Plat Nomor',
                      hintText: 'QR-VEH-D1001SYG',
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  onPressed: _scanInVehicleQr,
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.s2),
            FilledButton.icon(
              onPressed: _busy ? null : _submitGateReturn,
              icon: const Icon(Icons.login_rounded, size: 16),
              label: Text(_busy ? 'Mencatat...' : 'Catat Masuk Gerbang (3 Detik)'),
            ),
          ] else ...[
            if (_keyQueue.isEmpty)
              const Text(
                'Tidak ada unit aktif (CHECKED_OUT) yang menunggu penyerahan kunci.',
                style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
              )
            else
              for (final item in _keyQueue)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(AppTokens.s2),
                  decoration: BoxDecoration(
                    color: item.gateReturnedAt != null
                        ? AppTokens.maintenanceSoft
                        : AppTokens.subtle,
                    borderRadius: BorderRadius.circular(AppTokens.rSm),
                    border: Border.all(color: AppTokens.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.plateNumber} · ${item.bookingCode}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              item.postCheckinCompletedAt != null
                                  ? 'Inspeksi akhir OK — siap terima kunci'
                                  : item.gateReturnedAt != null
                                      ? 'Sudah masuk gerbang (menunggu inspeksi/kunci)'
                                      : 'Sedang di jalan',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: _busy ? null : () => _confirmKeyDialog(item),
                        child: const Text('Terima', style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                ),
          ],

          if (_statusMsg != null) ...[
            const SizedBox(height: AppTokens.s2),
            Container(
              padding: const EdgeInsets.all(AppTokens.s2),
              decoration: BoxDecoration(
                color: _isError ? AppTokens.overdueSoft : AppTokens.availableSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                _statusMsg!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _isError ? AppTokens.overdue : AppTokens.available,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
