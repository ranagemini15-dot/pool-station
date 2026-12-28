import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/document_verify_model.dart';
import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/sync/offline_sync_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_confirm_dialog.dart';
import '../../shared/widgets/checklist_item_tile.dart';
import '../../shared/widgets/qr_scanner_sheet.dart';
import 'widgets/security_qr_verify_card.dart';
import 'widgets/security_sop_gate_card.dart';

class HandoverScreen extends ConsumerStatefulWidget {
  const HandoverScreen({super.key, this.initialBookingId});

  final String? initialBookingId;

  @override
  ConsumerState<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends ConsumerState<HandoverScreen> {
  String _mode = 'CHECK_OUT'; // CHECK_OUT | CHECK_IN
  bool _initialResolved = false;
  bool _loading = true;
  bool _submitting = false;
  String? _errorMsg;
  DateTime _inspectionStartedAt = DateTime.now();
  static const Uuid _txUuid = Uuid();

  List<BookingModel> _bookings = const [];
  List<VehicleModel> _vehicles = const [];
  List<InspectionTemplateModel> _templates = const [];
  final Map<String, bool> _checklistState = {};
  final Map<String, bool> _docChecklistState = {
    'DOC_STNK': false,
    'DOC_SIM': false,
    'DOC_KEYS_CARDS': false,
    'DOC_SURAT_JALAN': false,
  };
  final Map<String, String> _checkoutPhotoUrls = {};
  bool _readyConfirmed = false;
  bool _uploadingPhoto = false;
  final ImagePicker _picker = ImagePicker();

  static const List<(String, String)> _kDocItems = [
    ('DOC_STNK', 'STNK asli & pajak kendaraan masih aktif'),
    ('DOC_SIM', 'SIM pengemudi asli & masih berlaku'),
    ('DOC_KEYS_CARDS', 'Kunci kendaraan, kartu E-Toll / BBM siap'),
    ('DOC_SURAT_JALAN', 'Surat Jalan / dokumen tugas sudah dicek'),
  ];

  static const List<(String, String)> _kCheckoutPhotoSlots = [
    ('FRONT', 'Depan (+ Plat)'),
    ('LEFT', 'Samping Kiri'),
    ('BACK', 'Belakang (+ Plat)'),
    ('RIGHT', 'Samping Kanan'),
    ('ODOMETER_FUEL', 'Odo & BBM Bar'),
  ];

  bool get _checkoutDocsReady =>
      _docChecklistState.values.every((v) => v);

  bool get _checkoutPhotosReady =>
      _kCheckoutPhotoSlots.every((s) => (_checkoutPhotoUrls[s.$1] ?? '').isNotEmpty);

  bool get _checkoutNotesReady => _notesCtrl.text.trim().length >= 3;

  bool get _checkoutOdoReady =>
      (int.tryParse(_odoCtrl.text.trim()) ?? -1) > 0;

  bool get _checkoutAllPrereqsMet =>
      _mode != 'CHECK_OUT' ||
      (_checkoutDocsReady &&
          _checkoutPhotosReady &&
          _checkoutNotesReady &&
          _checkoutOdoReady);

  Future<void> _captureCheckoutPhoto(String slotKey) async {
    if (_selectedBookingId == null) {
      setState(() => _errorMsg = 'Pilih tiket booking terlebih dahulu.');
      return;
    }
    final booking = _bookings
        .where((b) => b.id == _selectedBookingId)
        .firstOrNull;
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 75,
      );
      if (shot == null) return;
      final bytes = await shot.readAsBytes();
      setState(() {
        _uploadingPhoto = true;
        _errorMsg = null;
      });
      final url = await ref.read(poolStationApiProvider).uploadMediaBytes(
            bytes: bytes,
            filename: shot.name.isNotEmpty ? shot.name : '${slotKey.toLowerCase()}.jpg',
            category: 'inspections',
            bookingId: _selectedBookingId,
            tripCode: booking?.bookingCode,
            expenseCategory: slotKey,
          );
      if (!mounted) return;
      setState(() {
        _checkoutPhotoUrls[slotKey] = url;
        _uploadingPhoto = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        _errorMsg = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        _errorMsg = 'Gagal mengunggah foto $slotKey: $e';
      });
    }
  }

  String? _selectedBookingId;
  final _qrCtrl = TextEditingController();
  final _odoCtrl = TextEditingController(text: '25000');
  final _etollCtrl = TextEditingController();
  final _latCtrl = TextEditingController(text: '-6.9435');
  final _lonCtrl = TextEditingController(text: '107.6512');
  final _notesCtrl = TextEditingController();
  double _fuelPct = 80;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _qrCtrl.dispose();
    _odoCtrl.dispose();
    _etollCtrl.dispose();
    _latCtrl.dispose();
    _lonCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData({String? preferredBookingId}) async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final api = ref.read(poolStationApiProvider);
      var targetStatus = _mode == 'CHECK_OUT' ? 'APPROVED' : 'CHECKED_OUT';

      final vehFuture = api.getVehicles();
      var bookings = await api.getBookings(status: targetStatus);
      final vehicles = await vehFuture;

      // Auto-switch to CHECK_IN when deep-linked to a CHECKED_OUT booking
      final targetId = preferredBookingId ?? widget.initialBookingId;
      if (!_initialResolved &&
          targetId != null &&
          !bookings.any((b) => b.id == targetId)) {
        final checkedOutList = await api.getBookings(status: 'CHECKED_OUT');
        if (checkedOutList.any((b) => b.id == targetId)) {
          _mode = 'CHECK_IN';
          targetStatus = 'CHECKED_OUT';
          bookings = checkedOutList;
        }
      }
      _initialResolved = true;

      if (!mounted) return;
      String? selectedId = preferredBookingId ?? _selectedBookingId ?? widget.initialBookingId;
      if (selectedId == null || !bookings.any((b) => b.id == selectedId)) {
        selectedId = bookings.firstOrNull?.id;
      }

      setState(() {
        _bookings = bookings;
        _vehicles = vehicles;
        _selectedBookingId = selectedId;
      });
      await _syncSelectedVehicleAndTemplates();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleSecurityQrVerified(DocumentVerifyModel res) async {
    if (!res.valid || res.bookingId.isEmpty) return;

    final nextMode =
        res.status.toUpperCase() == 'CHECKED_OUT' ? 'CHECK_IN' : 'CHECK_OUT';
    final alreadyLoaded =
        _mode == nextMode && _bookings.any((b) => b.id == res.bookingId);

    if (alreadyLoaded) {
      setState(() => _selectedBookingId = res.bookingId);
      await _syncSelectedVehicleAndTemplates();
    } else {
      setState(() {
        _mode = nextMode;
        _selectedBookingId = res.bookingId;
      });
      await _loadData(preferredBookingId: res.bookingId);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTokens.primary,
        content: Text(
          'Form $nextMode disinkronkan ke ${res.plateNumber.isNotEmpty ? res.plateNumber : res.bookingCode}.',
        ),
      ),
    );
  }

  VehicleModel? get _selectedVehicle {
    final booking =
        _bookings.where((b) => b.id == _selectedBookingId).firstOrNull;
    if (booking == null) return null;
    return _vehicles.where((v) => v.id == booking.vehicleId).firstOrNull;
  }

  Future<void> _syncSelectedVehicleAndTemplates() async {
    final veh = _selectedVehicle;
    if (veh == null) {
      if (!mounted) return;
      setState(() {
        _templates = const [];
        _checklistState.clear();
      });
      return;
    }
    _qrCtrl.text = veh.qrCode;
    _odoCtrl.text = '${veh.currentOdometerKm}';

    try {
      final list = await ref
          .read(poolStationApiProvider)
          .getInspectionTemplates(vehicleCategory: veh.category);
      await ref
          .read(offlineSyncProvider.notifier)
          .cacheInspectionTemplates(veh.category, list);
      if (!mounted) return;
      setState(() {
        _templates = list;
        _checklistState.clear();
        _inspectionStartedAt = DateTime.now();
        // Anti-pencil-whipping: item wajib diverifikasi eksplisit oleh petugas/pengemudi.
        for (final t in list) {
          _checklistState[t.itemCode] = false;
        }
      });
    } catch (_) {
      final cached = await ref
          .read(offlineSyncProvider.notifier)
          .loadCachedInspectionTemplates(veh.category);
      if (!mounted) return;
      setState(() {
        _templates = cached;
        _checklistState.clear();
        _inspectionStartedAt = DateTime.now();
        for (final t in cached) {
          _checklistState[t.itemCode] = false;
        }
      });
    }
  }

  Future<void> _openQrScanner() async {
    final scanned = await QrScannerSheet.show(
      context,
      initialValue: _qrCtrl.text,
      suggestedQr: _selectedVehicle?.qrCode,
    );
    if (scanned != null && scanned.isNotEmpty) {
      setState(() => _qrCtrl.text = scanned);
    }
  }

  Future<void> _submit() async {
    setState(() => _errorMsg = null);
    if (_selectedBookingId == null) {
      setState(() => _errorMsg = 'Pilih tiket booking terlebih dahulu.');
      return;
    }
    if (_qrCtrl.text.trim().isEmpty) {
      setState(() => _errorMsg = 'Kode QR kendaraan wajib diisi.');
      return;
    }
    final odo = int.tryParse(_odoCtrl.text.trim());
    if (odo == null || odo < 0 || (_mode == 'CHECK_OUT' && odo <= 0)) {
      setState(
        () => _errorMsg = _mode == 'CHECK_OUT'
            ? 'Odometer awal wajib diisi (> 0 km).'
            : 'Odometer KM harus angka valid >= 0.',
      );
      return;
    }

    if (_mode == 'CHECK_OUT') {
      if (!_checkoutDocsReady) {
        setState(() => _errorMsg = 'Pastikan seluruh checklist dokumen sudah dicentang.');
        return;
      }
      if (!_checkoutPhotosReady) {
        setState(() => _errorMsg = 'Wajib lengkapi 5 foto (Depan+Plat, Samping Kiri, Belakang+Plat, Samping Kanan, dan Odo & BBM Bar).');
        return;
      }
      if (!_checkoutNotesReady) {
        setState(() => _errorMsg = 'Catatan tambahan kondisi kendaraan wajib diisi minimal 3 karakter.');
        return;
      }
      if (!_readyConfirmed) {
        setState(() => _errorMsg = 'Centang konfirmasi siap memulai perjalanan terlebih dahulu.');
        return;
      }
    }

    final durationSec = DateTime.now()
        .difference(_inspectionStartedAt)
        .inSeconds
        .clamp(0, 86400);
    if (_templates.isNotEmpty && durationSec < 5) {
      setState(
        () => _errorMsg =
            'Mohon lakukan inspeksi fisik kendaraan minimal 5 detik sebelum menyimpan.',
      );
      return;
    }

    final mergedChecklist = Map<String, bool>.from(_checklistState);
    final orderedPhotos = <String>[];
    if (_mode == 'CHECK_OUT') {
      mergedChecklist.addAll(_docChecklistState);
      for (final slot in _kCheckoutPhotoSlots) {
        final u = _checkoutPhotoUrls[slot.$1];
        if (u != null && u.isNotEmpty) orderedPhotos.add(u);
      }
    }

    final lat = double.tryParse(_latCtrl.text.trim());
    final lon = double.tryParse(_lonCtrl.text.trim());
    final payload = HandoverPayload(
      vehicleQrCode: _qrCtrl.text.trim(),
      odometerKm: odo,
      fuelLevelPct: _fuelPct.round(),
      cardBalance: double.tryParse(_etollCtrl.text.trim()),
      checklistResult: mergedChecklist,
      photoUrls: orderedPhotos,
      gps: (lat != null && lon != null)
          ? GpsPointPayload(latitude: lat, longitude: lon)
          : null,
      notes: _notesCtrl.text.trim(),
      inspectionDurationSec: durationSec,
      clientSubmittedAt: DateTime.now().toUtc().toIso8601String(),
      offlineQueued: false,
    );

    final txId = _txUuid.v4();
    setState(() => _submitting = true);
    try {
      final api = ref.read(poolStationApiProvider);
      if (_mode == 'CHECK_OUT') {
        await api.checkOut(
          bookingId: _selectedBookingId!,
          payload: payload,
          idempotencyKey: txId,
        );
      } else {
        await api.checkIn(
          bookingId: _selectedBookingId!,
          payload: payload,
          idempotencyKey: txId,
        );
      }
      if (!mounted) return;
      await AppConfirmDialog.show(
        context,
        title: _mode == 'CHECK_OUT'
            ? 'Check-Out Tercatat'
            : 'Check-In Tervalidasi',
        description:
            'QR: ${_qrCtrl.text.trim()}\nOdometer: $odo km · BBM: ${_fuelPct.round()}%',
        confirmLabel: 'OK',
      );
      if (!mounted) return;
      await _loadData();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isNetworkError) {
        final offlineMap = Map<String, dynamic>.from(payload.toJson());
        offlineMap['offline_queued'] = true;
        final endpoint = _mode == 'CHECK_OUT'
            ? '/bookings/${_selectedBookingId!}/check-out'
            : '/bookings/${_selectedBookingId!}/check-in';
        await ref.read(offlineSyncProvider.notifier).enqueueTransaction(
              clientTxId: txId,
              bookingId: _selectedBookingId!,
              actionType: _mode,
              endpoint: endpoint,
              payload: offlineMap,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTokens.maintenance,
            content: Text(
              'Tersimpan Offline — akan disinkronkan otomatis saat sinyal kembali.',
            ),
          ),
        );
        setState(() {
          _errorMsg =
              'Tersimpan Offline — akan disinkronkan otomatis saat sinyal kembali.';
        });
      } else {
        setState(() => _errorMsg = e.toString());
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeBookingId = _bookings.any((b) => b.id == _selectedBookingId)
        ? _selectedBookingId
        : null;
    final passedCount = _templates
        .where((t) => _checklistState[t.itemCode] == true)
        .length;

    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: () => _loadData(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // MedServ Teal Strip + Overlapping Mode Switcher
          Stack(
            children: [
              Container(
                height: 40,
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
                  padding: const EdgeInsets.all(6),
                  elevated: true,
                  child: Row(
                    children: [
                      Expanded(
                        child: _ModeTab(
                          label: 'Check-Out',
                          icon: Icons.logout_rounded,
                          selected: _mode == 'CHECK_OUT',
                          onTap: () {
                            if (_mode == 'CHECK_OUT') return;
                            setState(() => _mode = 'CHECK_OUT');
                            _loadData();
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _ModeTab(
                          label: 'Check-In',
                          icon: Icons.login_rounded,
                          selected: _mode == 'CHECK_IN',
                          onTap: () {
                            if (_mode == 'CHECK_IN') return;
                            setState(() => _mode = 'CHECK_IN');
                            _loadData();
                          },
                        ),
                      ),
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
                // Panel Verifikasi QR Cetakan khusus Pos Security / Admin GA
                SecuritySopGateCard(onCompletedAction: _loadData),
                const SizedBox(height: AppTokens.s3),
                SecurityQrVerifyCard(
                  onVerifiedBooking: _handleSecurityQrVerified,
                ),

                if (_errorMsg != null)
                  Container(
                    padding: const EdgeInsets.all(AppTokens.s3),
                    margin: const EdgeInsets.only(bottom: AppTokens.s3),
                    decoration: BoxDecoration(
                      color: AppTokens.overdueSoft,
                      borderRadius: BorderRadius.circular(AppTokens.rMd),
                      border: Border.all(
                        color: AppTokens.overdue.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      _errorMsg!,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTokens.overdue,
                      ),
                    ),
                  ),

                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppTokens.primary,
                      ),
                    ),
                  )
                else if (_bookings.isEmpty)
                  AppCard(
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: AppTokens.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.qr_code_scanner_rounded,
                            color: AppTokens.primary,
                          ),
                        ),
                        const SizedBox(height: AppTokens.s3),
                        Text(
                          _mode == 'CHECK_OUT'
                              ? 'Belum ada booking APPROVED untuk Check-Out.'
                              : 'Belum ada booking CHECKED_OUT untuk Check-In.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppTokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          key: ValueKey('ho_$safeBookingId'),
                          initialValue: safeBookingId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Tiket Booking',
                          ),
                          items: _bookings
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b.id,
                                  child: Text(
                                    '${b.bookingCode} — ${b.destination}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                                                    onChanged: (val) {
                            setState(() => _selectedBookingId = val);
                            _syncSelectedVehicleAndTemplates();
                          },
                        ),
                        if (safeBookingId != null) ...[
                          const SizedBox(height: AppTokens.s2),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => context.push(
                                    '/bookings/$safeBookingId/document?type=SURAT_JALAN',
                                  ),
                                  icon: const Icon(
                                    Icons.description_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Surat Jalan PDF',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppTokens.s2),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () => context.push(
                                    '/bookings/$safeBookingId/document?type=GATE_PASS',
                                  ),
                                  icon: const Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Gate Pass PDF',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: AppTokens.s3),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _qrCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Kode QR Unit',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Container(
                              height: 48,
                              width: 48,
                              decoration: BoxDecoration(
                                color: AppTokens.primarySoft,
                                borderRadius: BorderRadius.circular(
                                  AppTokens.rSm,
                                ),
                                border: Border.all(
                                  color: AppTokens.primary
                                      .withValues(alpha: 0.35),
                                ),
                              ),
                              child: IconButton(
                                onPressed: _openQrScanner,
                                icon: const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: AppTokens.primary,
                                ),
                                tooltip: 'Scan QR',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.s3),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _odoCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Odometer (KM)',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: TextField(
                                controller: _etollCtrl,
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
                              'Level BBM / Baterai',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTokens.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_fuelPct.round()}%',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.primary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ),
                        SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            activeTrackColor: AppTokens.primary,
                            inactiveTrackColor: AppTokens.border,
                            thumbColor: AppTokens.primary,
                            overlayColor:
                                AppTokens.primary.withValues(alpha: 0.14),
                          ),
                          child: Slider(
                            value: _fuelPct,
                            min: 0,
                            max: 100,
                            divisions: 20,
                            onChanged: (v) => setState(() => _fuelPct = v),
                          ),
                        ),
                        const SizedBox(height: AppTokens.s2),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _latCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Latitude GPS',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: TextField(
                                controller: _lonCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Longitude GPS',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.s3),
                        TextField(
                          controller: _notesCtrl,
                          maxLines: 2,
                          onChanged: (_) => setState(() {
                            if (!_checkoutAllPrereqsMet) {
                              _readyConfirmed = false;
                            }
                          }),
                          decoration: InputDecoration(
                            labelText: _mode == 'CHECK_OUT'
                                ? 'Catatan Tambahan Kondisi (Wajib) *'
                                : 'Catatan Kondisi (Opsional)',
                            hintText: _mode == 'CHECK_OUT'
                                ? 'Contoh: Bodi mulus, ban & lampu normal, siap jalan'
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.s4),

                  if (_mode == 'CHECK_OUT') ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  '1. Checklist Kesiapan Dokumen',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppTokens.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '${_docChecklistState.values.where((v) => v).length}/${_kDocItems.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _checkoutDocsReady
                                      ? AppTokens.available
                                      : AppTokens.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          for (final d in _kDocItems)
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              activeColor: AppTokens.primary,
                              title: Text(
                                d.$2,
                                style: const TextStyle(fontSize: 12),
                              ),
                              value: _docChecklistState[d.$1] ?? false,
                              onChanged: (v) => setState(() {
                                _docChecklistState[d.$1] = v ?? false;
                                if (!_checkoutAllPrereqsMet) {
                                  _readyConfirmed = false;
                                }
                              }),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  '2. Foto Wajib 4 Sisi + Odo & BBM Bar',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: AppTokens.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '${_checkoutPhotoUrls.length}/${_kCheckoutPhotoSlots.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _checkoutPhotosReady
                                      ? AppTokens.available
                                      : AppTokens.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.s2),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final slot in _kCheckoutPhotoSlots)
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        (_checkoutPhotoUrls[slot.$1] ?? '')
                                                .isNotEmpty
                                            ? AppTokens.available
                                            : AppTokens.primary,
                                    side: BorderSide(
                                      color: (_checkoutPhotoUrls[slot.$1] ?? '')
                                              .isNotEmpty
                                          ? AppTokens.available
                                          : AppTokens.border,
                                    ),
                                  ),
                                  onPressed: _uploadingPhoto || _submitting
                                      ? null
                                      : () => _captureCheckoutPhoto(slot.$1),
                                  icon: Icon(
                                    (_checkoutPhotoUrls[slot.$1] ?? '')
                                            .isNotEmpty
                                        ? Icons.check_circle_rounded
                                        : Icons.add_a_photo_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    slot.$2,
                                    style: const TextStyle(fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                          if (_uploadingPhoto)
                            const Padding(
                              padding: EdgeInsets.only(top: AppTokens.s2),
                              child: Text(
                                'Mengunggah foto inspeksi ke Object Storage...',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTokens.primary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                  ],

                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Checklist Inspeksi Dinamis',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                      ),
                      if (_templates.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppTokens.primarySoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '$passedCount/${_templates.length} Baik',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s2),

                  if (_templates.isEmpty)
                    const AppCard(
                      child: Text(
                        'Tidak ada item checklist khusus untuk kategori kendaraan ini.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (final item in _templates)
                      ChecklistItemTile(
                        label: item.itemLabel,
                        code: item.itemCode,
                        isRequired: item.isRequired,
                        value: _checklistState[item.itemCode] ?? false,
                        onChanged: (v) => setState(
                          () => _checklistState[item.itemCode] = v,
                        ),
                      ),

                  const SizedBox(height: AppTokens.s4),
                  if (_mode == 'CHECK_OUT') ...[
                    Container(
                      padding: const EdgeInsets.all(AppTokens.s3),
                      decoration: BoxDecoration(
                        color: _checkoutAllPrereqsMet
                            ? AppTokens.availableSoft
                            : AppTokens.dueSoonSoft,
                        borderRadius: BorderRadius.circular(AppTokens.rMd),
                        border: Border.all(
                          color: _checkoutAllPrereqsMet
                              ? AppTokens.available
                              : AppTokens.dueSoon.withValues(alpha: 0.45),
                        ),
                      ),
                      child: CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: AppTokens.available,
                        value: _readyConfirmed,
                        onChanged: _checkoutAllPrereqsMet
                            ? (v) =>
                                setState(() => _readyConfirmed = v ?? false)
                            : null,
                        title: const Text(
                          '3. Saya pastikan dokumen siap, 5 foto (4 sisi + plat nomor + odo/BBM bar) terunggah, dan catatan tambahan lengkap untuk memulai perjalanan.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                  ],
                  FilledButton.icon(
                    onPressed: (_submitting ||
                            _uploadingPhoto ||
                            (_mode == 'CHECK_OUT' &&
                                (!_checkoutAllPrereqsMet || !_readyConfirmed)))
                        ? null
                        : _submit,
                    icon: Icon(
                      _mode == 'CHECK_OUT'
                          ? Icons.logout_rounded
                          : Icons.login_rounded,
                    ),
                    label: Text(
                      _submitting
                          ? 'Memproses...'
                          : _mode == 'CHECK_OUT'
                              ? 'Simpan Check-Out Unit'
                              : 'Validasi Radius & Check-In',
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTokens.rSm);
    return Material(
      color: selected ? AppTokens.primary : AppTokens.transparent,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? AppTokens.surface : AppTokens.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppTokens.surface : AppTokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
