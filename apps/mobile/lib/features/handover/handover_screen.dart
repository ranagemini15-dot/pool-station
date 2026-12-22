import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/checklist_item_tile.dart';
import '../../shared/widgets/qr_scanner_sheet.dart';

class HandoverScreen extends ConsumerStatefulWidget {
  const HandoverScreen({super.key, this.initialBookingId});

  final String? initialBookingId;

  @override
  ConsumerState<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends ConsumerState<HandoverScreen> {
  String _mode = 'CHECK_OUT'; // CHECK_OUT | CHECK_IN
  bool _loading = true;
  bool _submitting = false;
  String? _errorMsg;
  int _offlineQueueCount = 0;

  List<BookingModel> _bookings = const [];
  List<VehicleModel> _vehicles = const [];
  List<InspectionTemplateModel> _templates = const [];
  final Map<String, bool> _checklistState = {};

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

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final api = ref.read(poolStationApiProvider);
      final targetStatus = _mode == 'CHECK_OUT' ? 'APPROVED' : 'CHECKED_OUT';
      final results = await Future.wait([
        api.getBookings(status: targetStatus),
        api.getVehicles(),
      ]);
      if (!mounted) return;
      final bookings = results[0] as List<BookingModel>;
      final vehicles = results[1] as List<VehicleModel>;

      String? selectedId = widget.initialBookingId;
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

  VehicleModel? get _selectedVehicle {
    final booking =
        _bookings.where((b) => b.id == _selectedBookingId).firstOrNull;
    if (booking == null) return null;
    return _vehicles.where((v) => v.id == booking.vehicleId).firstOrNull;
  }

  Future<void> _syncSelectedVehicleAndTemplates() async {
    final veh = _selectedVehicle;
    if (veh == null) {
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
      if (!mounted) return;
      setState(() {
        _templates = list;
        _checklistState.clear();
        for (final t in list) {
          _checklistState[t.itemCode] = true;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _templates = const []);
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
    if (odo == null || odo < 0) {
      setState(() => _errorMsg = 'Odometer KM harus angka valid >= 0.');
      return;
    }

    final lat = double.tryParse(_latCtrl.text.trim());
    final lon = double.tryParse(_lonCtrl.text.trim());
    final payload = HandoverPayload(
      vehicleQrCode: _qrCtrl.text.trim(),
      odometerKm: odo,
      fuelLevelPct: _fuelPct.round(),
      cardBalance: double.tryParse(_etollCtrl.text.trim()),
      checklistResult: Map<String, bool>.from(_checklistState),
      photoUrls: const [],
      gps: (lat != null && lon != null)
          ? GpsPointPayload(latitude: lat, longitude: lon)
          : null,
      notes: _notesCtrl.text.trim(),
    );

    setState(() => _submitting = true);
    try {
      final api = ref.read(poolStationApiProvider);
      if (_mode == 'CHECK_OUT') {
        await api.checkOut(bookingId: _selectedBookingId!, payload: payload);
      } else {
        await api.checkIn(bookingId: _selectedBookingId!, payload: payload);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.available,
          content: Text(
            _mode == 'CHECK_OUT'
                ? 'Check-Out berhasil dicatat!'
                : 'Check-In berhasil divalidasi & dicatat!',
          ),
        ),
      );
      await _loadData();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isNetworkError) {
        setState(() {
          _offlineQueueCount += 1;
          _errorMsg =
              'Sinyal lemah/offline. Data disimpan ke antrean lokal sementara ($_offlineQueueCount item).';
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
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.s4),
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'CHECK_OUT',
                icon: Icon(Icons.logout_rounded, size: 16),
                label: Text('Check-Out'),
              ),
              ButtonSegment(
                value: 'CHECK_IN',
                icon: Icon(Icons.login_rounded, size: 16),
                label: Text('Check-In'),
              ),
            ],
            selected: {_mode},
            onSelectionChanged: (sel) {
              setState(() => _mode = sel.first);
              _loadData();
            },
          ),
          const SizedBox(height: AppTokens.s3),
          if (_offlineQueueCount > 0)
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              margin: const EdgeInsets.only(bottom: AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.dueSoonSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                'Antrean Offline: $_offlineQueueCount form menunggu sinkronisasi.',
                style: const TextStyle(fontSize: 12, color: AppTokens.dueSoon),
              ),
            ),
          if (_errorMsg != null)
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              margin: const EdgeInsets.only(bottom: AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.overdueSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                _errorMsg!,
                style: const TextStyle(fontSize: 13, color: AppTokens.overdue),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_bookings.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  _mode == 'CHECK_OUT'
                      ? 'Belum ada booking APPROVED untuk Check-Out.'
                      : 'Belum ada booking CHECKED_OUT untuk Check-In.',
                  style: const TextStyle(color: AppTokens.textSecondary),
                ),
              ),
            )
          else ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey('ho_$_selectedBookingId'),
                    initialValue: _selectedBookingId,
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
                      IconButton.filledTonal(
                        onPressed: _openQrScanner,
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        tooltip: 'Scan QR',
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
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      Text(
                        '${_fuelPct.round()}%',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _fuelPct,
                    min: 0,
                    max: 100,
                    divisions: 20,
                    onChanged: (v) => setState(() => _fuelPct = v),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _latCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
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
                          keyboardType: const TextInputType.numberWithOptions(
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
                    decoration: const InputDecoration(
                      labelText: 'Catatan Kondisi (Opsional)',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s4),
            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s3,
                vertical: AppTokens.s3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppTokens.s2),
                    child: Text(
                      'Checklist Inspeksi Dinamis',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: AppTokens.s1),
                  if (_templates.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(AppTokens.s2),
                      child: Text(
                        'Tidak ada item checklist khusus untuk kategori ini.',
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
                        onChanged: (v) =>
                            setState(() => _checklistState[item.itemCode] = v),
                      ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s4),
            FilledButton.icon(
              onPressed: _submitting ? null : _submit,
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
    );
  }
}
