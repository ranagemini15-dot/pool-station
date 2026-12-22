import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';

class BookingFormScreen extends ConsumerStatefulWidget {
  const BookingFormScreen({super.key, this.initialVehicleId});

  final String? initialVehicleId;

  @override
  ConsumerState<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends ConsumerState<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();

  List<VehicleModel> _vehicles = const [];
  List<PoolModel> _pools = const [];
  List<AvailableDriverModel> _drivers = const [];
  bool _loadingRefs = true;
  bool _loadingDrivers = false;
  bool _submitting = false;
  String? _errorMsg;

  String? _vehicleId;
  String? _pickupPoolId;
  String? _returnPoolId;
  String _tripPurpose = 'OPERASIONAL';
  String _driverMode = 'SELF';
  String? _internalDriverId;

  late DateTime _startTime;
  late DateTime _endTime;

  final _destCtrl = TextEditingController();
  final _paxCtrl = TextEditingController(text: '2');
  final _notesCtrl = TextEditingController();

  // EXTERNAL_DRIVER fields + Digital Waiver
  final _extNameCtrl = TextEditingController();
  final _extRelCtrl = TextEditingController();
  final _extPhoneCtrl = TextEditingController();
  final _extLicenseNoCtrl = TextEditingController();
  final _extLicenseExpCtrl = TextEditingController(text: '2028-09-10');
  final _extKtpUrlCtrl = TextEditingController(
    text: 's3://pool-pii/encrypted/ktp-mobile.enc',
  );
  final _extSimUrlCtrl = TextEditingController(
    text: 's3://pool-pii/encrypted/sim-mobile.enc',
  );
  bool _waiverAccepted = false;

  @override
  void initState() {
    super.initState();
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    _startTime = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 9, 0);
    _endTime = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 12, 0);
    _loadRefs();
  }

  @override
  void dispose() {
    _destCtrl.dispose();
    _paxCtrl.dispose();
    _notesCtrl.dispose();
    _extNameCtrl.dispose();
    _extRelCtrl.dispose();
    _extPhoneCtrl.dispose();
    _extLicenseNoCtrl.dispose();
    _extLicenseExpCtrl.dispose();
    _extKtpUrlCtrl.dispose();
    _extSimUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadRefs() async {
    setState(() => _loadingRefs = true);
    try {
      final api = ref.read(poolStationApiProvider);
      final results = await Future.wait([api.getVehicles(), api.getPools()]);
      if (!mounted) return;
      final vehicles = results[0] as List<VehicleModel>;
      final pools = results[1] as List<PoolModel>;
      setState(() {
        _vehicles = vehicles;
        _pools = pools;
        _vehicleId = widget.initialVehicleId ??
            vehicles.where((v) => v.isBookable).firstOrNull?.id;
        _pickupPoolId = pools.firstOrNull?.id;
        _returnPoolId = pools.firstOrNull?.id;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _loadingRefs = false);
    }
  }

  Future<void> _loadDrivers() async {
    if (_driverMode != 'INTERNAL_DRIVER' || !_endTime.isAfter(_startTime)) {
      return;
    }
    setState(() => _loadingDrivers = true);
    try {
      final list = await ref.read(poolStationApiProvider).getAvailableDrivers(
            startTime: formatRfc3339Local(_startTime),
            endTime: formatRfc3339Local(_endTime),
          );
      if (!mounted) return;
      setState(() {
        _drivers = list;
        _internalDriverId = list.firstOrNull?.driverId;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _drivers = const [];
        _internalDriverId = null;
      });
    } finally {
      if (mounted) setState(() => _loadingDrivers = false);
    }
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final current = isStart ? _startTime : _endTime;
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;

    setState(() {
      final next = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (isStart) {
        _startTime = next;
        if (!_endTime.isAfter(_startTime)) {
          _endTime = _startTime.add(const Duration(hours: 3));
        }
      } else {
        _endTime = next;
      }
    });
    await _loadDrivers();
  }

  Future<void> _submit() async {
    setState(() => _errorMsg = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_vehicleId == null) {
      setState(() => _errorMsg = 'Pilih kendaraan terlebih dahulu.');
      return;
    }
    if (!_endTime.isAfter(_startTime)) {
      setState(
        () => _errorMsg = 'Waktu selesai harus lebih besar dari waktu mulai.',
      );
      return;
    }
    if (_driverMode == 'INTERNAL_DRIVER' && _internalDriverId == null) {
      setState(
        () => _errorMsg = 'Tidak ada supir internal yang dipilih/tersedia.',
      );
      return;
    }
    if (_driverMode == 'EXTERNAL_DRIVER' && !_waiverAccepted) {
      setState(
        () => _errorMsg =
            'Anda wajib menyetujui Digital Waiver untuk EXTERNAL_DRIVER.',
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final payload = CreateBookingPayload(
        vehicleId: _vehicleId!,
        pickupPoolId: _pickupPoolId,
        returnPoolId: _returnPoolId,
        tripPurpose: _tripPurpose,
        driverMode: _driverMode,
        internalDriverId:
            _driverMode == 'INTERNAL_DRIVER' ? _internalDriverId : null,
        destination: _destCtrl.text.trim(),
        passengerCount: int.tryParse(_paxCtrl.text.trim()) ?? 1,
        startTime: formatRfc3339Local(_startTime),
        endTime: formatRfc3339Local(_endTime),
        notes: _notesCtrl.text.trim(),
        externalDriver: _driverMode == 'EXTERNAL_DRIVER'
            ? ExternalDriverPayload(
                name: _extNameCtrl.text.trim(),
                relation: _extRelCtrl.text.trim(),
                phone: _extPhoneCtrl.text.trim(),
                licenseNo: _extLicenseNoCtrl.text.trim(),
                licenseExpiry: _extLicenseExpCtrl.text.trim(),
                ktpUrl: _extKtpUrlCtrl.text.trim(),
                simUrl: _extSimUrlCtrl.text.trim(),
                waiverAccepted: _waiverAccepted,
              )
            : null,
      );

      final created =
          await ref.read(poolStationApiProvider).createBooking(payload);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.available,
          content: Text('Booking ${created.bookingCode} berhasil diajukan.'),
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/vehicles');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Booking Kendaraan')),
      body: _loadingRefs
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(AppTokens.s4),
                children: [
                  if (_errorMsg != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: AppTokens.s4),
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
                          color: AppTokens.overdue,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Detail Kendaraan & Jadwal',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppTokens.s3),
                        DropdownButtonFormField<String>(
                          key: ValueKey('veh_$_vehicleId'),
                          initialValue: _vehicleId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Kendaraan',
                          ),
                          items: _vehicles
                              .map(
                                (v) => DropdownMenuItem(
                                  value: v.id,
                                  child: Text(
                                    '${v.plateNumber} — ${v.brand} ${v.model} (${v.status})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) => setState(() => _vehicleId = val),
                        ),
                        const SizedBox(height: AppTokens.s3),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDateTime(isStart: true),
                                icon: const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  formatDateTimeId(
                                    formatRfc3339Local(_startTime),
                                  ),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDateTime(isStart: false),
                                icon: const Icon(Icons.stop_rounded, size: 16),
                                label: Text(
                                  formatDateTimeId(
                                    formatRfc3339Local(_endTime),
                                  ),
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.s3),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _tripPurpose,
                                decoration: const InputDecoration(
                                  labelText: 'Tujuan',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'OPERASIONAL',
                                    child: Text('OPERASIONAL'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'PRIBADI',
                                    child: Text('PRIBADI'),
                                  ),
                                ],
                                onChanged: (val) => setState(
                                  () => _tripPurpose = val ?? 'OPERASIONAL',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: TextFormField(
                                controller: _paxCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Penumpang',
                                ),
                                validator: (v) {
                                  final n = int.tryParse(v ?? '');
                                  if (n == null || n <= 0) return 'Min 1';
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.s3),
                        DropdownButtonFormField<String>(
                          initialValue: _driverMode,
                          decoration: const InputDecoration(
                            labelText: 'Mode Pengemudi',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'SELF',
                              child: Text('SELF (Setir Sendiri)'),
                            ),
                            DropdownMenuItem(
                              value: 'INTERNAL_DRIVER',
                              child: Text('INTERNAL_DRIVER (Supir HRIS)'),
                            ),
                            DropdownMenuItem(
                              value: 'EXTERNAL_DRIVER',
                              child: Text('EXTERNAL_DRIVER (Pihak Ketiga)'),
                            ),
                          ],
                          onChanged: (val) {
                            setState(() => _driverMode = val ?? 'SELF');
                            if (val == 'INTERNAL_DRIVER') _loadDrivers();
                          },
                        ),
                        if (_driverMode == 'INTERNAL_DRIVER') ...[
                          const SizedBox(height: AppTokens.s3),
                          if (_loadingDrivers)
                            const LinearProgressIndicator()
                          else if (_drivers.isEmpty)
                            const Text(
                              'Tidak ada supir internal yang memenuhi SHIFT & bebas bentrok.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTokens.dueSoon,
                              ),
                            )
                          else
                            DropdownButtonFormField<String>(
                              key: ValueKey('drv_$_internalDriverId'),
                              initialValue: _internalDriverId,
                              decoration: const InputDecoration(
                                labelText: 'Pilih Supir Internal',
                              ),
                              items: _drivers
                                  .map(
                                    (d) => DropdownMenuItem(
                                      value: d.driverId,
                                      child: Text(
                                        '${d.fullName} (${d.simType ?? "SIM A"})',
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) =>
                                  setState(() => _internalDriverId = val),
                            ),
                        ],
                        const SizedBox(height: AppTokens.s3),
                        TextFormField(
                          controller: _destCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Destinasi / Lokasi Tujuan',
                            hintText: 'Contoh: Kantor Cabang Bandung',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                        ),
                        const SizedBox(height: AppTokens.s3),
                        TextFormField(
                          controller: _notesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'Catatan (Opsional)',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_driverMode == 'EXTERNAL_DRIVER') ...[
                    const SizedBox(height: AppTokens.s4),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.verified_user_outlined,
                                color: AppTokens.dueSoon,
                                size: 20,
                              ),
                              SizedBox(width: AppTokens.s2),
                              Expanded(
                                child: Text(
                                  'Data Supir Eksternal & Digital Waiver (UU PDP)',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.s3),
                          TextFormField(
                            controller: _extNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nama Lengkap Supir',
                            ),
                            validator: (v) =>
                                (_driverMode == 'EXTERNAL_DRIVER' &&
                                        (v == null || v.trim().isEmpty))
                                    ? 'Wajib diisi'
                                    : null,
                          ),
                          const SizedBox(height: AppTokens.s3),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _extRelCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Hubungan',
                                    hintText: 'Adik Kandung',
                                  ),
                                  validator: (v) =>
                                      (_driverMode == 'EXTERNAL_DRIVER' &&
                                              (v == null || v.trim().isEmpty))
                                          ? 'Wajib'
                                          : null,
                                ),
                              ),
                              const SizedBox(width: AppTokens.s2),
                              Expanded(
                                child: TextFormField(
                                  controller: _extPhoneCtrl,
                                  keyboardType: TextInputType.phone,
                                  decoration: const InputDecoration(
                                    labelText: 'No. HP',
                                  ),
                                  validator: (v) =>
                                      (_driverMode == 'EXTERNAL_DRIVER' &&
                                              (v == null || v.trim().isEmpty))
                                          ? 'Wajib'
                                          : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.s3),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _extLicenseNoCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'No. SIM',
                                  ),
                                  validator: (v) =>
                                      (_driverMode == 'EXTERNAL_DRIVER' &&
                                              (v == null || v.trim().isEmpty))
                                          ? 'Wajib'
                                          : null,
                                ),
                              ),
                              const SizedBox(width: AppTokens.s2),
                              Expanded(
                                child: TextFormField(
                                  controller: _extLicenseExpCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Exp SIM (YYYY-MM-DD)',
                                  ),
                                  validator: (v) =>
                                      (_driverMode == 'EXTERNAL_DRIVER' &&
                                              (v == null || v.trim().isEmpty))
                                          ? 'Wajib'
                                          : null,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.s3),
                          TextFormField(
                            controller: _extKtpUrlCtrl,
                            decoration: const InputDecoration(
                              labelText: 'URL Foto KTP (Terenkripsi)',
                            ),
                            validator: (v) =>
                                (_driverMode == 'EXTERNAL_DRIVER' &&
                                        (v == null || v.trim().isEmpty))
                                    ? 'Wajib'
                                    : null,
                          ),
                          const SizedBox(height: AppTokens.s3),
                          TextFormField(
                            controller: _extSimUrlCtrl,
                            decoration: const InputDecoration(
                              labelText: 'URL Foto SIM (Terenkripsi)',
                            ),
                            validator: (v) =>
                                (_driverMode == 'EXTERNAL_DRIVER' &&
                                        (v == null || v.trim().isEmpty))
                                    ? 'Wajib'
                                    : null,
                          ),
                          const SizedBox(height: AppTokens.s2),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: _waiverAccepted,
                            onChanged: (v) =>
                                setState(() => _waiverAccepted = v ?? false),
                            title: const Text(
                              'Saya menyetujui Digital Waiver dan bertanggung jawab penuh atas penggunaan unit oleh supir eksternal.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: AppTokens.s4),
                  if (_pools.isNotEmpty)
                    Text(
                      'Pool default: ${_pools.first.code} — ${_pools.first.name}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  const SizedBox(height: AppTokens.s3),
                  FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(
                      _submitting ? 'Mengirim...' : 'Kirim Pengajuan Booking',
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
