import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_confirm_dialog.dart';

const List<String> _shortDays = [
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

const List<int> _slotHours = [
  7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18,
];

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
  List<BookingModel> _existingBookings = const [];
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

  late DateTime _selectedDate;
  late DateTime _startTime;
  late DateTime _endTime;
  int _durationHours = 3;

  final _destCtrl = TextEditingController();
  final _paxCtrl = TextEditingController(text: '2');
  final _notesCtrl = TextEditingController();

  // EXTERNAL_DRIVER fields + Digital Waiver (UU PDP)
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
    _selectedDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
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
      final vehFuture = api.getVehicles();
      final poolFuture = api.getPools();
      final bkgFuture = api.getBookings().catchError((_) => <BookingModel>[]);

      final vehicles = await vehFuture;
      final pools = await poolFuture;
      final bookings = await bkgFuture;
      if (!mounted) return;
      setState(() {
        _vehicles = vehicles;
        _pools = pools;
        _existingBookings = bookings;
        _vehicleId = (widget.initialVehicleId != null &&
                vehicles.any((v) => v.id == widget.initialVehicleId))
            ? widget.initialVehicleId
            : vehicles.where((v) => v.isBookable).firstOrNull?.id;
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

  bool _isSlotBusy(DateTime slotStart, DateTime slotEnd) {
    if (_vehicleId == null) return false;
    for (final b in _existingBookings) {
      if (b.vehicleId != _vehicleId) continue;
      if (const {
        'CANCELLED',
        'REJECTED',
        'COMPLETED',
        'CHECKED_IN',
        'AUTO_RELEASED',
      }.contains(b.status.toUpperCase())) {
        continue;
      }
      final bStart = DateTime.tryParse(b.startTime)?.toLocal();
      final bEnd = DateTime.tryParse(b.endTime)?.toLocal();
      if (bStart == null || bEnd == null) continue;
      if (slotStart.isBefore(bEnd) && slotEnd.isAfter(bStart)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _selectDayChip(DateTime day) async {
    setState(() {
      _selectedDate = day;
      _startTime = DateTime(day.year, day.month, day.day, _startTime.hour, 0);
      _endTime = _startTime.add(Duration(hours: _durationHours));
    });
    await _loadDrivers();
  }

  Future<void> _selectStartSlot(int hour) async {
    setState(() {
      _startTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        hour,
        0,
      );
      _endTime = _startTime.add(Duration(hours: _durationHours));
    });
    await _loadDrivers();
  }

  Future<void> _selectDuration(int hours) async {
    setState(() {
      _durationHours = hours;
      _endTime = _startTime.add(Duration(hours: hours));
    });
    await _loadDrivers();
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
        _selectedDate = DateTime(date.year, date.month, date.day);
        _startTime = next;
        if (!_endTime.isAfter(_startTime)) {
          _endTime = _startTime.add(Duration(hours: _durationHours));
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

      // MedServ Centered Confirmation Modal (Ice Teal Icon Badge)
      await AppConfirmDialog.show(
        context,
        title: 'Booking Berhasil Diajukan',
        description:
            'Kode: ${created.bookingCode}\nTujuan: ${created.destination}\nJadwal: ${formatDateTimeId(created.startTime)}',
        confirmLabel: 'Selesai',
      );
      if (!mounted) return;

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

  List<DateTime> get _upcomingDays {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(6, (i) => today.add(Duration(days: i)));
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  Widget build(BuildContext context) {
    final safeVehicleId =
        _vehicles.any((v) => v.id == _vehicleId) ? _vehicleId : null;
    final safePickupPoolId =
        _pools.any((p) => p.id == _pickupPoolId) ? _pickupPoolId : null;
    final safeReturnPoolId =
        _pools.any((p) => p.id == _returnPoolId) ? _returnPoolId : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Booking Kendaraan')),
      body: _loadingRefs
          ? const Center(
              child: CircularProgressIndicator(color: AppTokens.primary),
            )
          : Form(
              key: _formKey,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // Teal Strip + Overlapping Vehicle Picker Card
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
                          elevated: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Pilih Kendaraan & Pool',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: AppTokens.s3),
                              DropdownButtonFormField<String>(
                                key: ValueKey('veh_$safeVehicleId'),
                                initialValue: safeVehicleId,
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
                                onChanged: (val) {
                                  setState(() => _vehicleId = val);
                                },
                              ),
                              if (_pools.isNotEmpty) ...[
                                const SizedBox(height: AppTokens.s3),
                                Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        key: ValueKey('pk_$safePickupPoolId'),
                                        initialValue: safePickupPoolId,
                                        isExpanded: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Pool Ambil',
                                        ),
                                        items: _pools
                                            .map(
                                              (p) => DropdownMenuItem(
                                                value: p.id,
                                                child: Text(
                                                  p.code,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) =>
                                            setState(() => _pickupPoolId = val),
                                      ),
                                    ),
                                    const SizedBox(width: AppTokens.s2),
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        key: ValueKey('rt_$safeReturnPoolId'),
                                        initialValue: safeReturnPoolId,
                                        isExpanded: true,
                                        decoration: const InputDecoration(
                                          labelText: 'Pool Kembali',
                                        ),
                                        items: _pools
                                            .map(
                                              (p) => DropdownMenuItem(
                                                value: p.id,
                                                child: Text(
                                                  p.code,
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                        onChanged: (val) =>
                                            setState(() => _returnPoolId = val),
                                      ),
                                    ),
                                  ],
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
                        if (_errorMsg != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: AppTokens.s4),
                            padding: const EdgeInsets.all(AppTokens.s3),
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
                                color: AppTokens.overdue,
                                fontSize: 13,
                              ),
                            ),
                          ),

                        // MedServ Schedule Date Strip + Free/Busy/Selected Time Slot Grid
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Jadwal & Slot Waktu',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: AppTokens.s3),
                              Row(
                                children: [
                                  for (final day in _upcomingDays) ...[
                                    Expanded(
                                      child: GestureDetector(
                                        onTap: () => _selectDayChip(day),
                                        child: Container(
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: AppTokens.s2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _sameDay(day, _selectedDate)
                                                ? AppTokens.primary
                                                : AppTokens.surface,
                                            borderRadius: BorderRadius.circular(
                                              AppTokens.rSm,
                                            ),
                                            border: Border.all(
                                              color: _sameDay(day, _selectedDate)
                                                  ? AppTokens.primary
                                                  : AppTokens.border,
                                            ),
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                day.day.toString().padLeft(2, '0'),
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                  color: _sameDay(
                                                    day,
                                                    _selectedDate,
                                                  )
                                                      ? AppTokens.surface
                                                      : AppTokens.textPrimary,
                                                  fontFeatures: const [
                                                    FontFeature.tabularFigures(),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                _shortDays[day.weekday - 1],
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: _sameDay(
                                                    day,
                                                    _selectedDate,
                                                  )
                                                      ? AppTokens.surface
                                                          .withValues(alpha: 0.9)
                                                      : AppTokens.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: AppTokens.s3),
                              // Legend matching MedServ screenshot
                              const Row(
                                children: [
                                  _LegendDot(
                                    color: AppTokens.surface,
                                    borderColor: AppTokens.border,
                                    label: 'Tersedia',
                                  ),
                                  SizedBox(width: AppTokens.s3),
                                  _LegendDot(
                                    color: AppTokens.primarySoft,
                                    borderColor: AppTokens.primary,
                                    label: 'Dipilih',
                                  ),
                                  SizedBox(width: AppTokens.s3),
                                  _LegendDot(
                                    color: AppTokens.outOfServiceSoft,
                                    borderColor: AppTokens.border,
                                    label: 'Terpakai',
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppTokens.s3),
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _slotHours.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  childAspectRatio: 2.6,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                                itemBuilder: (_, idx) {
                                  final hour = _slotHours[idx];
                                  final slotStart = DateTime(
                                    _selectedDate.year,
                                    _selectedDate.month,
                                    _selectedDate.day,
                                    hour,
                                    0,
                                  );
                                  final slotEnd = slotStart.add(
                                    const Duration(hours: 1),
                                  );
                                  final busy = _isSlotBusy(slotStart, slotEnd);
                                  final selected = _sameDay(
                                        _startTime,
                                        _selectedDate,
                                      ) &&
                                      slotStart.isBefore(_endTime) &&
                                      slotEnd.isAfter(_startTime);
                                  final label =
                                      '${hour.toString().padLeft(2, '0')}:00';

                                  return Material(
                                    color: busy
                                        ? AppTokens.outOfServiceSoft
                                        : selected
                                            ? AppTokens.primarySoft
                                            : AppTokens.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.rSm,
                                    ),
                                    child: InkWell(
                                      onTap: busy
                                          ? null
                                          : () => _selectStartSlot(hour),
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.rSm,
                                      ),
                                      child: Container(
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            AppTokens.rSm,
                                          ),
                                          border: Border.all(
                                            color: selected
                                                ? AppTokens.primary
                                                : AppTokens.border,
                                            width: selected ? 1.5 : 1,
                                          ),
                                        ),
                                        child: Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: busy
                                                ? AppTokens.textMuted
                                                : selected
                                                    ? AppTokens.primary
                                                    : AppTokens.textPrimary,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: AppTokens.s3),
                              Wrap(
                                spacing: AppTokens.s2,
                                runSpacing: AppTokens.s2,
                                children: [
                                  for (final entry in const [
                                    (1, '1 Jam'),
                                    (2, '2 Jam'),
                                    (3, '3 Jam'),
                                    (4, '4 Jam'),
                                    (8, '8 Jam'),
                                  ])
                                    ChoiceChip(
                                      label: Text(entry.$2),
                                      selected: _durationHours == entry.$1,
                                      selectedColor: AppTokens.primary,
                                      checkmarkColor: AppTokens.surface,
                                      labelStyle: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _durationHours == entry.$1
                                            ? AppTokens.surface
                                            : AppTokens.textSecondary,
                                      ),
                                      onSelected: (_) =>
                                          _selectDuration(entry.$1),
                                    ),
                                ],
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: AppTokens.s3,
                                ),
                                child: Divider(
                                  height: 1,
                                  color: AppTokens.border,
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _pickDateTime(isStart: true),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTokens.textPrimary,
                                        side: const BorderSide(
                                          color: AppTokens.border,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 16,
                                        color: AppTokens.primary,
                                      ),
                                      label: Text(
                                        formatDateTimeId(
                                          formatRfc3339Local(_startTime),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: AppTokens.s2),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _pickDateTime(isStart: false),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppTokens.textPrimary,
                                        side: const BorderSide(
                                          color: AppTokens.border,
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.stop_rounded,
                                        size: 16,
                                        color: AppTokens.primary,
                                      ),
                                      label: Text(
                                        formatDateTimeId(
                                          formatRfc3339Local(_endTime),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: AppTokens.s4),

                        // Detail Perjalanan & Pengemudi
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Detail Perjalanan & Pengemudi',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                ),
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
                                        () =>
                                            _tripPurpose = val ?? 'OPERASIONAL',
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
                                    child: Text(
                                      'EXTERNAL_DRIVER (Pihak Ketiga)',
                                    ),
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
                                  const LinearProgressIndicator(
                                    color: AppTokens.primary,
                                  )
                                else if (_drivers.isEmpty)
                                  Container(
                                    padding: const EdgeInsets.all(AppTokens.s3),
                                    decoration: BoxDecoration(
                                      color: AppTokens.dueSoonSoft,
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.rSm,
                                      ),
                                    ),
                                    child: const Text(
                                      'Tidak ada supir internal yang memenuhi SHIFT & bebas bentrok pada slot ini.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppTokens.dueSoon,
                                      ),
                                    ),
                                  )
                                else ...[
                                  const Text(
                                    'Pilih Supir Tersedia',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTokens.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: AppTokens.s2),
                                  for (final d in _drivers)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: AppTokens.s2,
                                      ),
                                      child: AppCard(
                                        padding: const EdgeInsets.all(
                                          AppTokens.s3,
                                        ),
                                        color: _internalDriverId == d.driverId
                                            ? AppTokens.primarySoft
                                            : AppTokens.subtle,
                                        borderColor:
                                            _internalDriverId == d.driverId
                                                ? AppTokens.primary
                                                : AppTokens.border,
                                        onTap: () => setState(
                                          () => _internalDriverId = d.driverId,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              _internalDriverId == d.driverId
                                                  ? Icons.check_circle_rounded
                                                  : Icons
                                                      .radio_button_unchecked_rounded,
                                              size: 18,
                                              color:
                                                  _internalDriverId == d.driverId
                                                      ? AppTokens.primary
                                                      : AppTokens.textMuted,
                                            ),
                                            const SizedBox(width: AppTokens.s2),
                                            Expanded(
                                              child: Text(
                                                '${d.fullName} (${d.simType ?? "SIM A"})',
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                  color: _internalDriverId ==
                                                          d.driverId
                                                      ? AppTokens.primary
                                                      : AppTokens.textPrimary,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ],
                              const SizedBox(height: AppTokens.s3),
                              TextFormField(
                                controller: _destCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Destinasi / Lokasi Tujuan',
                                  hintText: 'Contoh: Kantor Cabang Bandung',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'Wajib diisi'
                                        : null,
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
                            borderColor:
                                AppTokens.dueSoon.withValues(alpha: 0.45),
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
                                                    (v == null ||
                                                        v.trim().isEmpty))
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
                                                    (v == null ||
                                                        v.trim().isEmpty))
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
                                                    (v == null ||
                                                        v.trim().isEmpty))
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
                                                    (v == null ||
                                                        v.trim().isEmpty))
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
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  activeColor: AppTokens.primary,
                                  value: _waiverAccepted,
                                  onChanged: (v) => setState(
                                    () => _waiverAccepted = v ?? false,
                                  ),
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
                        FilledButton(
                          onPressed: _submitting ? null : _submit,
                          child: Text(
                            _submitting
                                ? 'Mengirim...'
                                : 'Kirim Pengajuan Booking',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.borderColor,
    required this.label,
  });

  final Color color;
  final Color borderColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppTokens.textSecondary,
          ),
        ),
      ],
    );
  }
}
