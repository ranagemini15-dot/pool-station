import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../core/models/models.dart';
import '../../core/models/sop_workflow_models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/services/driver_gps_tracker_service.dart';
import '../../core/state/session_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';

class DriverTasksScreen extends ConsumerStatefulWidget {
  const DriverTasksScreen({super.key});

  @override
  ConsumerState<DriverTasksScreen> createState() => _DriverTasksScreenState();
}

class _DriverTasksScreenState extends ConsumerState<DriverTasksScreen> {
  bool _loading = true;
  String? _error;
  List<SopWorkflowModel> _workflows = const [];
  SopComplianceSummaryModel? _compliance;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(poolStationApiProvider);
      final session = ref.read(sessionProvider);

      final bookings = await api.getBookings();
      final activeBookings = bookings
          .where((b) => b.status == 'APPROVED' || b.status == 'CHECKED_OUT')
          .toList();

      final loaded = <SopWorkflowModel>[];
      for (final b in activeBookings) {
        try {
          final wf = await api.getSopBookingWorkflow(b.id);
          loaded.add(wf);
        } catch (_) {
          // skip jika booking tidak punya workflow
        }
      }

      SopComplianceSummaryModel? comp;
      try {
        comp = await api.getSopUserCompliance(session.userId);
      } catch (_) {
        comp = null;
      }

      // Sinkronisasi Auto-Start / Auto-Stop GPS Foreground Service (SOP Poin 3 & 6)
      final onTripGps = loaded
          .where((w) => w.isOnTrip && w.requiresGpsTracking)
          .firstOrNull;
      final tracker = ref.read(driverGpsTrackerProvider.notifier);
      if (onTripGps != null) {
        await tracker.startForTrip(
          bookingId: onTripGps.bookingId,
          bookingCode: onTripGps.bookingCode,
          plateNumber: onTripGps.plateNumber,
        );
      } else if (ref.read(driverGpsTrackerProvider).isTracking) {
        await tracker.stopTracking(
          reason: 'Mobil sudah masuk gerbang · GPS otomatis berhenti',
        );
      }

      if (!mounted) return;
      setState(() {
        _workflows = loaded;
        _compliance = comp;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat tugas supir: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtDateTime(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd MMM, HH:mm').format(dt.toLocal());
  }

  Future<String?> _captureCameraPhotoDataUrl() async {
    final shot = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 72,
    );
    if (shot == null) return null;
    final bytes = await shot.readAsBytes();
    return 'data:image/jpeg;base64,${base64Encode(bytes)}';
  }

  Future<void> _openPreCheckoutSheet(SopWorkflowModel wf) async {
    final odoCtrl = TextEditingController(text: '${wf.lastOdometerKm}');
    final etollCtrl = TextEditingController(text: '250000');
    double fuelPct = 85;
    final checklist = <String, bool>{};
    for (final ci in wf.checklistItems) {
      checklist[ci.code] = true;
    }
    final photos = <String>[];
    bool submitting = false;
    String? sheetErr;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s4,
                  AppTokens.s4,
                  MediaQuery.of(ctx).viewInsets.bottom + AppTokens.s4,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Cek Kondisi Awal (Pre-Check-Out)',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${wf.plateNumber} · ${wf.vehicleName} (${wf.bookingCode})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppTokens.s3),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: odoCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Odometer Awal (km)',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppTokens.s2),
                          Expanded(
                            child: TextField(
                              controller: etollCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Saldo E-Toll (Rp)',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.s3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Level BBM Awal',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTokens.textSecondary,
                            ),
                          ),
                          Text(
                            '${fuelPct.round()}%',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: fuelPct,
                        min: 0,
                        max: 100,
                        divisions: 20,
                        activeColor: AppTokens.primary,
                        onChanged: (v) => setSheetState(() => fuelPct = v),
                      ),
                      if (wf.checklistItems.isNotEmpty) ...[
                        const SizedBox(height: AppTokens.s2),
                        const Text(
                          'Checklist Kelengkapan Unit',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                        for (final ci in wf.checklistItems)
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            activeColor: AppTokens.primary,
                            title: Text(
                              '${ci.label}${ci.isRequired ? " *" : ""}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            value: checklist[ci.code] ?? true,
                            onChanged: (v) => setSheetState(
                              () => checklist[ci.code] = v ?? false,
                            ),
                          ),
                      ],
                      const SizedBox(height: AppTokens.s2),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Foto Kamera Wajib (${photos.length} foto)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: submitting
                                ? null
                                : () async {
                                    try {
                                      final dataUrl =
                                          await _captureCameraPhotoDataUrl();
                                      if (dataUrl != null) {
                                        setSheetState(() {
                                          photos.add(dataUrl);
                                          sheetErr = null;
                                        });
                                      }
                                    } catch (e) {
                                      setSheetState(
                                        () => sheetErr = 'Kamera gagal: $e',
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.camera_alt_rounded, size: 16),
                            label: const Text('Ambil Foto'),
                          ),
                        ],
                      ),
                      if (photos.isNotEmpty) ...[
                        const SizedBox(height: AppTokens.s2),
                        SizedBox(
                          height: 64,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: photos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final raw = photos[idx];
                              final comma = raw.indexOf(',');
                              final bytes = base64Decode(
                                comma >= 0 ? raw.substring(comma + 1) : raw,
                              );
                              return ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppTokens.rSm),
                                child: Image.memory(
                                  bytes,
                                  width: 64,
                                  height: 64,
                                  fit: BoxFit.cover,
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (sheetErr != null) ...[
                        const SizedBox(height: AppTokens.s2),
                        Text(
                          sheetErr!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTokens.overdue,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppTokens.s4),
                      FilledButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                final odo = int.tryParse(odoCtrl.text.trim()) ?? 0;
                                if (odo <= 0) {
                                  setSheetState(
                                    () => sheetErr = 'Odometer awal wajib diisi.',
                                  );
                                  return;
                                }
                                if (photos.isEmpty) {
                                  setSheetState(
                                    () => sheetErr =
                                        'Wajib ambil minimal 1 foto kamera (bodi/spidometer) sebelum QR keluar terbit.',
                                  );
                                  return;
                                }
                                setSheetState(() {
                                  submitting = true;
                                  sheetErr = null;
                                });
                                try {
                                  await ref
                                      .read(driverGpsTrackerProvider.notifier)
                                      .ensureLocationReady();
                                  await ref
                                      .read(poolStationApiProvider)
                                      .submitSopPreCheckout(
                                        bookingId: wf.bookingId,
                                        odometerKm: odo,
                                        fuelLevelPct: fuelPct.round(),
                                        etollBalance: double.tryParse(
                                                etollCtrl.text.trim()) ??
                                            0,
                                        checklist: checklist,
                                        photoUrls: photos,
                                      );
                                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                                } on ApiException catch (e) {
                                  setSheetState(() {
                                    submitting = false;
                                    sheetErr = e.message;
                                  });
                                } catch (e) {
                                  setSheetState(() {
                                    submitting = false;
                                    sheetErr = 'Gagal menyimpan: $e';
                                  });
                                }
                              },
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                        label: Text(
                          submitting
                              ? 'Menyimpan...'
                              : 'Simpan & Terbitkan QR Keluar',
                        ),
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

    odoCtrl.dispose();
    etollCtrl.dispose();

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTokens.available,
          content: Text(
            'Cek kondisi tersimpan! Tunjukkan QR Gate Pass ke Pos Security.',
          ),
        ),
      );
      await _load();
    }
  }

  Future<void> _openPostCheckinSheet(SopWorkflowModel wf) async {
    final startOdo = wf.preCheckoutOdometerKm ?? wf.lastOdometerKm;
    final odoCtrl = TextEditingController(text: '${startOdo + 10}');
    final etollCtrl = TextEditingController(text: '200000');
    final notesCtrl = TextEditingController();
    double fuelPct = 70;
    final photos = <String>[];
    bool submitting = false;
    String? sheetErr;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s4,
                  AppTokens.s4,
                  MediaQuery.of(ctx).viewInsets.bottom + AppTokens.s4,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Inspeksi Akhir di Parkiran (Post-Check-In)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.textPrimary,
                        ),
                      ),
                      Text(
                        '${wf.plateNumber} · KM Awal: $startOdo km',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppTokens.s3),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: odoCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Odometer Akhir (km)',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppTokens.s2),
                          Expanded(
                            child: TextField(
                              controller: etollCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Saldo Akhir E-Toll',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.s2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Level BBM Akhir',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTokens.textSecondary,
                            ),
                          ),
                          Text(
                            '${fuelPct.round()}%',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.primary,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: fuelPct,
                        min: 0,
                        max: 100,
                        divisions: 20,
                        activeColor: AppTokens.primary,
                        onChanged: (v) => setSheetState(() => fuelPct = v),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Foto Kondisi Akhir (${photos.length} foto)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: submitting
                                ? null
                                : () async {
                                    try {
                                      final dataUrl =
                                          await _captureCameraPhotoDataUrl();
                                      if (dataUrl != null) {
                                        setSheetState(() {
                                          photos.add(dataUrl);
                                          sheetErr = null;
                                        });
                                      }
                                    } catch (e) {
                                      setSheetState(
                                        () => sheetErr = 'Kamera gagal: $e',
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.camera_alt_rounded, size: 16),
                            label: const Text('Foto Kamera'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.s2),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Catatan Kondisi / Baret Baru (Opsional)',
                        ),
                      ),
                      if (sheetErr != null) ...[
                        const SizedBox(height: AppTokens.s2),
                        Text(
                          sheetErr!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTokens.overdue,
                          ),
                        ),
                      ],
                      const SizedBox(height: AppTokens.s4),
                      FilledButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                final odo = int.tryParse(odoCtrl.text.trim()) ?? 0;
                                if (odo < startOdo) {
                                  setSheetState(
                                    () => sheetErr =
                                        'KM akhir tidak boleh kurang dari KM awal ($startOdo km).',
                                  );
                                  return;
                                }
                                setSheetState(() {
                                  submitting = true;
                                  sheetErr = null;
                                });
                                try {
                                  await ref
                                      .read(poolStationApiProvider)
                                      .submitSopPostCheckin(
                                        bookingId: wf.bookingId,
                                        odometerKm: odo,
                                        fuelLevelPct: fuelPct.round(),
                                        etollBalance: double.tryParse(
                                                etollCtrl.text.trim()) ??
                                            0,
                                        photoUrls: photos,
                                        notes: notesCtrl.text.trim(),
                                      );
                                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                                } on ApiException catch (e) {
                                  setSheetState(() {
                                    submitting = false;
                                    sheetErr = e.message;
                                  });
                                } catch (e) {
                                  setSheetState(() {
                                    submitting = false;
                                    sheetErr = 'Gagal menyimpan: $e';
                                  });
                                }
                              },
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: Text(
                          submitting
                              ? 'Menyimpan...'
                              : 'Simpan Inspeksi Akhir',
                        ),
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

    odoCtrl.dispose();
    etollCtrl.dispose();
    notesCtrl.dispose();

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTokens.primary,
          content: Text(
            'Inspeksi akhir tersimpan. Segera serahkan Kunci, STNK & E-Toll ke Pos Security.',
          ),
        ),
      );
      await _load();
    }
  }

  Future<void> _showClarifyComplianceDialog(SopComplianceLogModel log) async {
    final ctrl = TextEditingController(text: log.userExplanation ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Klarifikasi Catatan Audit GPS',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${log.violationType} (${log.silenceMinutes} menit)',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTokens.overdue,
              ),
            ),
            const SizedBox(height: AppTokens.s2),
            TextField(
              controller: ctrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Jelaskan kronologi / alasan',
                hintText: 'Contoh: Melewati area tol/terowongan tanpa sinyal',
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
            child: const Text('Kirim Klarifikasi'),
          ),
        ],
      ),
    );
    final text = ctrl.text.trim();
    ctrl.dispose();

    if (ok == true && text.isNotEmpty) {
      try {
        await ref.read(poolStationApiProvider).clarifySopCompliance(
              logId: log.id,
              explanation: text,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTokens.available,
            content: Text('Klarifikasi terkirim untuk ditinjau Admin GA.'),
          ),
        );
        await _load();
      } on ApiException catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(backgroundColor: AppTokens.overdue, content: Text(e.message)),
        );
      }
    }
  }

  void _showLargeQrDialog(SopWorkflowModel wf) {
    final qrBytes = wf.qrImageBytes;
    if (qrBytes == null) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'QR Gate Pass — ${wf.plateNumber}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.memory(qrBytes, width: 220, height: 220),
            const SizedBox(height: AppTokens.s2),
            Text(
              wf.gatePassQr ?? wf.bookingCode,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTokens.primary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tunjukkan QR ini ke Pos Security untuk keluar gerbang & ambil Kunci/STNK/E-Toll.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: AppTokens.textSecondary),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gps = ref.watch(driverGpsTrackerProvider);
    final comp = _compliance;
    final openIncidents = (comp?.recentIncidents ?? const [])
        .where((e) => e.auditStatus == 'OPEN')
        .toList();

    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // MedServ Teal Strip + Overlapping GPS Foreground Tracker Card
          Stack(
            children: [
              Container(
                height: 46,
                width: double.infinity,
                color: AppTokens.primary,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s2,
                  AppTokens.s4,
                  0,
                ),
                child: AppCard(
                  elevated: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: gps.isGpsDisabled
                                  ? AppTokens.overdueSoft
                                  : gps.isTracking
                                      ? AppTokens.availableSoft
                                      : AppTokens.primarySoft,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              gps.isGpsDisabled
                                  ? Icons.location_off_rounded
                                  : gps.isTracking
                                      ? Icons.my_location_rounded
                                      : Icons.gps_fixed_rounded,
                              color: gps.isGpsDisabled
                                  ? AppTokens.overdue
                                  : gps.isTracking
                                      ? AppTokens.available
                                      : AppTokens.primary,
                            ),
                          ),
                          const SizedBox(width: AppTokens.s3),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  gps.isTracking
                                      ? 'GPS Perjalanan AKTIF (Foreground)'
                                      : 'Pelacakan GPS Siaga',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppTokens.textPrimary,
                                  ),
                                ),
                                Text(
                                  gps.statusLabel,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTokens.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (gps.isTracking)
                            IconButton(
                              tooltip: 'Kirim ping GPS sekarang',
                              onPressed: () => ref
                                  .read(driverGpsTrackerProvider.notifier)
                                  .pingNow(),
                              icon: const Icon(
                                Icons.sync_rounded,
                                color: AppTokens.primary,
                              ),
                            ),
                        ],
                      ),
                      if (gps.lastLat != null && gps.lastLon != null) ...[
                        const SizedBox(height: AppTokens.s2),
                        Text(
                          'Koordinat: ${gps.lastLat!.toStringAsFixed(5)}, ${gps.lastLon!.toStringAsFixed(5)}'
                          '${gps.queuedOfflineCount > 0 ? " · Antrean Offline: ${gps.queuedOfflineCount}" : ""}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTokens.textMuted,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                      if (gps.warningMessage != null) ...[
                        const SizedBox(height: AppTokens.s2),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppTokens.s2),
                          decoration: BoxDecoration(
                            color: AppTokens.overdueSoft,
                            borderRadius: BorderRadius.circular(AppTokens.rSm),
                          ),
                          child: Text(
                            gps.warningMessage!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.overdue,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.all(AppTokens.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Banner Audit Kepatuhan GPS 90 Hari (jika ada catatan)
                if (comp != null && comp.totalGpsViolations > 0) ...[
                  AppCard(
                    padding: const EdgeInsets.all(AppTokens.s3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: AppTokens.maintenance,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Catatan Audit GPS (90 Hari): ${comp.totalGpsViolations} insiden',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (openIncidents.isNotEmpty) ...[
                          const SizedBox(height: AppTokens.s2),
                          for (final inc in openIncidents.take(2))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${inc.violationType} (${inc.silenceMinutes}m)',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTokens.textSecondary,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _showClarifyComplianceDialog(inc),
                                    child: const Text(
                                      'Klarifikasi',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.s3),
                ],

                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(AppTokens.s3),
                    margin: const EdgeInsets.only(bottom: AppTokens.s3),
                    decoration: BoxDecoration(
                      color: AppTokens.overdueSoft,
                      borderRadius: BorderRadius.circular(AppTokens.rMd),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.overdue,
                      ),
                    ),
                  ),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tugas Perjalanan (SOP v2.7)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      '${_workflows.length} aktif',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s3),

                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: CircularProgressIndicator(color: AppTokens.primary),
                    ),
                  )
                else if (_workflows.isEmpty)
                  const AppCard(
                    child: Text(
                      'Belum ada penugasan APPROVED atau CHECKED_OUT saat ini. Tarik ke bawah untuk menyegarkan.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  )
                else
                  for (final wf in _workflows) ...[
                    _DriverWorkflowCard(
                      wf: wf,
                      fmtDateTime: _fmtDateTime,
                      onPreCheckout: () => _openPreCheckoutSheet(wf),
                      onShowLargeQr: () => _showLargeQrDialog(wf),
                      onPostCheckin: () => _openPostCheckinSheet(wf),
                      onOpenPdf: () => context.push(
                        '/bookings/${wf.bookingId}/document?type=SURAT_JALAN',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DriverWorkflowCard extends StatelessWidget {
  const _DriverWorkflowCard({
    required this.wf,
    required this.fmtDateTime,
    required this.onPreCheckout,
    required this.onShowLargeQr,
    required this.onPostCheckin,
    required this.onOpenPdf,
  });

  final SopWorkflowModel wf;
  final String Function(DateTime?) fmtDateTime;
  final VoidCallback onPreCheckout;
  final VoidCallback onShowLargeQr;
  final VoidCallback onPostCheckin;
  final VoidCallback onOpenPdf;

  @override
  Widget build(BuildContext context) {
    final qrBytes = wf.qrImageBytes;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${wf.plateNumber} — ${wf.vehicleName}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    Text(
                      '${wf.bookingCode} · ${wf.requesterName} (${wf.requesterDepartment})',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              AppStatusChip(status: wf.bookingStatus),
            ],
          ),
          const SizedBox(height: AppTokens.s2),
          Text(
            'Tujuan: ${wf.destination}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTokens.textPrimary,
            ),
          ),
          Text(
            'Jadwal: ${fmtDateTime(wf.startTime)} s/d ${fmtDateTime(wf.endTime)}',
            style: const TextStyle(
              fontSize: 11,
              color: AppTokens.textSecondary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppTokens.s2),
            child: Divider(height: 1),
          ),

          // Tahap 1: Wajib Cek Kondisi Awal + Kamera sebelum QR Keluar Terbit
          if (wf.needsPreCheckout)
            FilledButton.icon(
              onPressed: onPreCheckout,
              icon: const Icon(Icons.camera_alt_rounded, size: 18),
              label: const Text('1. Cek Kondisi Awal (Kamera Wajib)'),
            ),

          // Tahap 2: QR Gate Pass aktif -> tunjukkan ke Pos Security
          if (wf.readyForGate && qrBytes != null) ...[
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.availableSoft,
                borderRadius: BorderRadius.circular(AppTokens.rMd),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: onShowLargeQr,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppTokens.surface,
                        borderRadius: BorderRadius.circular(AppTokens.rSm),
                      ),
                      child: Image.memory(qrBytes, width: 76, height: 76),
                    ),
                  ),
                  const SizedBox(width: AppTokens.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'QR Gate Pass Siap!',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.available,
                          ),
                        ),
                        Text(
                          wf.gatePassQr ?? wf.bookingCode,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                        const Text(
                          'Tunjukkan ke Pos Security untuk keluar & ambil Kunci/STNK/E-Toll.',
                          style: TextStyle(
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
            const SizedBox(height: AppTokens.s2),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onShowLargeQr,
                    icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                    label: const Text('Perbesar QR'),
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onOpenPdf,
                    icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                    label: const Text('Surat Jalan'),
                  ),
                ),
              ],
            ),
          ],

          // Tahap 3: Sedang dalam perjalanan (GPS aktif di Foreground)
          if (wf.isOnTrip) ...[
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                'Sedang dalam perjalanan. Saat tiba kembali di pool, minta Pos Security memindai Stiker QR mobil (${wf.vehicleQrCode}) agar GPS berhenti otomatis.',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTokens.primary,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.s2),
            OutlinedButton.icon(
              onPressed: onOpenPdf,
              icon: const Icon(Icons.description_outlined, size: 16),
              label: const Text('Lihat Surat Jalan PDF'),
            ),
          ],

          // Tahap 4: Mobil sudah masuk gerbang -> isi inspeksi akhir di parkiran
          if (wf.needsPostCheckin)
            FilledButton.icon(
              onPressed: onPostCheckin,
              icon: const Icon(Icons.fact_check_rounded, size: 18),
              label: const Text('Isi Inspeksi Akhir Parkiran'),
            ),

          // Tahap 5: Inspeksi selesai -> serahkan kunci fisik ke Pos Security
          if (wf.awaitingKeyHandover)
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.maintenanceSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: const Text(
                'Inspeksi akhir tersimpan. Segera serahkan Kunci, STNK & Kartu E-Toll ke Pos Security agar tugas ditutup (COMPLETED).',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.maintenance,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
