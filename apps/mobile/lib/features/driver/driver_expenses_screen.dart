import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/sop_workflow_models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/storage/offline_db.dart';
import '../../core/sync/offline_sync_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';

const List<(String, String, IconData)> _kDriverExpenseCategories = [
  ('FUEL', 'Bensin / BBM', Icons.local_gas_station_rounded),
  ('ETOLL', 'Tol / E-Toll', Icons.toll_rounded),
  ('TIRE_REPAIR', 'Tambal Ban', Icons.tire_repair_rounded),
  ('PARKING', 'Parkir', Icons.local_parking_rounded),
  ('WASH', 'Cuci Unit', Icons.local_car_wash_rounded),
  ('MEAL', 'Uang Makan', Icons.restaurant_rounded),
  ('FINE', 'Tilang', Icons.gavel_rounded),
  ('OTHER', 'Lainnya', Icons.receipt_outlined),
];

String _expenseCategoryLabel(String code) {
  for (final c in _kDriverExpenseCategories) {
    if (c.$1 == code.toUpperCase()) return c.$2;
  }
  return code;
}

IconData _expenseCategoryIcon(String code) {
  for (final c in _kDriverExpenseCategories) {
    if (c.$1 == code.toUpperCase()) return c.$3;
  }
  return Icons.receipt_outlined;
}

class _TaskOption {
  const _TaskOption({
    required this.taskKind,
    required this.id,
    required this.code,
    required this.label,
  });

  final String taskKind; // POOL_BOOKING | DRIVER_ASSIGNMENT
  final String id;
  final String code;
  final String label;
}

class DriverExpensesScreen extends ConsumerStatefulWidget {
  const DriverExpensesScreen({super.key});

  @override
  ConsumerState<DriverExpensesScreen> createState() =>
      _DriverExpensesScreenState();
}

class _DriverExpensesScreenState extends ConsumerState<DriverExpensesScreen> {
  final ImagePicker _picker = ImagePicker();
  final NumberFormat _rupiah =
      NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

  bool _loading = true;
  String? _error;
  String _categoryFilter = '';
  final TextEditingController _searchCtrl = TextEditingController();
  DriverExpenseListResponse? _feed;
  List<_TaskOption> _taskOptions = const [];
  List<FuelTypeRefModel> _fuelTypes = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(poolStationApiProvider);
      final results = await Future.wait<dynamic>([
        api.getDriverExpenses(
          category: _categoryFilter.isEmpty ? null : _categoryFilter,
          taskCode: _searchCtrl.text.trim().isEmpty
              ? null
              : _searchCtrl.text.trim(),
        ),
        api.getDriverUnifiedSchedule().catchError(
              (_) => const DriverUnifiedScheduleModel(
                poolBookings: [],
                driverAssignments: [],
                hrisSchedules: [],
              ),
            ),
      ]);

      final feed = results[0] as DriverExpenseListResponse;
      final sched = results[1] as DriverUnifiedScheduleModel;
      final options = <_TaskOption>[
        for (final b in sched.poolBookings)
          _TaskOption(
            taskKind: 'POOL_BOOKING',
            id: b.bookingId,
            code: b.bookingCode,
            label: 'POOL · ${b.plateNumber} (${b.bookingCode})',
          ),
        for (final a in sched.driverAssignments)
          _TaskOption(
            taskKind: 'DRIVER_ASSIGNMENT',
            id: a.id,
            code: a.assignmentCode,
            label: 'DIREKSI · ${a.requesterName} (${a.assignmentCode})',
          ),
      ];

      List<FuelTypeRefModel> fuelTypes = const [];
      try {
        fuelTypes = await api.getFuelTypeReferences();
        await OfflineDb.instance.saveFuelTypesCache(
          fuelTypes.map((f) => f.toJson()).toList(),
        );
      } catch (_) {
        final cached = await OfflineDb.instance.getFuelTypesCache();
        fuelTypes = cached.map(FuelTypeRefModel.fromJson).toList();
      }

      if (!mounted) return;
      setState(() {
        _feed = feed;
        _taskOptions = options;
        _fuelTypes = fuelTypes;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat laporan biaya: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openExpenseForm({DriverExpenseReportModel? existing}) async {
    final isEdit = existing != null;
    String selectedTaskKey = _taskOptions.isNotEmpty
        ? '${_taskOptions.first.taskKind}:${_taskOptions.first.id}'
        : '';
    if (isEdit) {
      final refId = existing.taskKind == 'POOL_BOOKING'
          ? (existing.bookingId ?? '')
          : (existing.driverAssignmentId ?? '');
      selectedTaskKey = '${existing.taskKind}:$refId';
    }

    String category = existing?.expenseCategory ?? 'FUEL';
    String billedTo = existing?.billedTo ?? 'COMPANY';
    String selectedFuelCode = existing?.fuelTypeCode ??
        (_fuelTypes.isNotEmpty ? _fuelTypes.first.code : '');
    bool isFullTank = existing?.isFullTank ?? false;
    bool litersManual = isEdit && existing.liters != null;
    final amountCtrl = TextEditingController(
      text: existing != null ? existing.amount.round().toString() : '',
    );
    final litersCtrl = TextEditingController(
      text: existing?.liters != null ? existing!.liters.toString() : '',
    );
    final merchantCtrl =
        TextEditingController(text: existing?.merchantName ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    double selectedFuelPrice() {
      final found =
          _fuelTypes.where((f) => f.code == selectedFuelCode).firstOrNull;
      return found?.pricePerLiter ?? 0;
    }

    void recalcLiters() {
      if (category != 'FUEL' || litersManual) return;
      final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
      final price = selectedFuelPrice();
      if (amt > 0 && price > 0) {
        litersCtrl.text = (amt / price).toStringAsFixed(2);
      }
    }

    String uploadedUrl = existing?.receiptImageUrl ?? '';
    Uint8List? localPreviewBytes;
    String? localReceiptFilename;
    bool uploading = false;
    bool submitting = false;
    String? sheetErr;

    final api = ref.read(poolStationApiProvider);

    Future<void> pickAndUpload(
      ImageSource source,
      void Function(void Function()) setSheetState,
    ) async {
      String? bindBookingId;
      String? bindAssignmentId;
      String? bindTripCode;
      if (isEdit) {
        bindBookingId =
            existing.taskKind == 'POOL_BOOKING' ? existing.bookingId : null;
        bindAssignmentId = existing.taskKind == 'DRIVER_ASSIGNMENT'
            ? existing.driverAssignmentId
            : null;
        bindTripCode = existing.taskCode;
      } else {
        final match = _taskOptions
            .where((o) => '${o.taskKind}:${o.id}' == selectedTaskKey)
            .firstOrNull ?? (_taskOptions.isNotEmpty ? _taskOptions.first : null);
        if (match != null) {
          bindBookingId =
              match.taskKind == 'POOL_BOOKING' ? match.id : null;
          bindAssignmentId =
              match.taskKind == 'DRIVER_ASSIGNMENT' ? match.id : null;
          bindTripCode = match.code;
        }
      }

      try {
        final shot = await _picker.pickImage(
          source: source,
          maxWidth: 1440,
          maxHeight: 1440,
          imageQuality: 78,
        );
        if (shot == null) return;
        final bytes = await shot.readAsBytes();
        setSheetState(() {
          localPreviewBytes = bytes;
          localReceiptFilename = shot.name.isNotEmpty ? shot.name : 'nota.jpg';
          uploading = true;
          sheetErr = null;
        });
        final serverUrl = await api.uploadExpenseReceipt(
          bytes: bytes,
          filename: localReceiptFilename!,
          bookingId: bindBookingId,
          driverAssignmentId: bindAssignmentId,
          tripCode: bindTripCode,
          expenseCategory: category,
        );
        setSheetState(() {
          uploadedUrl = serverUrl;
          uploading = false;
        });
      } on ApiException catch (e) {
        setSheetState(() {
          uploading = false;
          sheetErr = (!isEdit && e.isNetworkError)
              ? 'Sedang offline — foto nota akan disimpan & diunggah otomatis saat sinyal kembali.'
              : e.message;
        });
      } catch (e) {
        setSheetState(() {
          uploading = false;
          sheetErr = 'Gagal unggah foto nota: $e';
        });
      }
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final safeKey = _taskOptions
                  .any((o) => '${o.taskKind}:${o.id}' == selectedTaskKey)
              ? selectedTaskKey
              : (_taskOptions.isNotEmpty
                  ? '${_taskOptions.first.taskKind}:${_taskOptions.first.id}'
                  : null);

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
                      isEdit
                          ? 'Update Biaya & Foto Nota'
                          : 'Catat Biaya Perjalanan + Foto Nota',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    const Text(
                      'Foto nota otomatis terikat pada kode perjalanan di Object Storage.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    if (!isEdit) ...[
                      if (_taskOptions.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(AppTokens.s2),
                          decoration: BoxDecoration(
                            color: AppTokens.dueSoonSoft,
                            borderRadius: BorderRadius.circular(AppTokens.rSm),
                          ),
                          child: const Text(
                            'Belum ada penugasan Pool atau Non-Pool Direksi aktif untuk ditautkan.',
                            style: TextStyle(fontSize: 11),
                          ),
                        )
                      else
                        DropdownButtonFormField<String>(
                          key: ValueKey('task_$safeKey'),
                          initialValue: safeKey,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Pilih Perjalanan / Tugas *',
                          ),
                          items: _taskOptions
                              .map(
                                (o) => DropdownMenuItem(
                                  value: '${o.taskKind}:${o.id}',
                                  child: Text(
                                    o.label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: submitting
                              ? null
                              : (v) => setSheetState(
                                    () => selectedTaskKey = v ?? '',
                                  ),
                        ),
                      const SizedBox(height: AppTokens.s3),
                    ],
                    const Text(
                      'Kategori Biaya',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in _kDriverExpenseCategories)
                          ChoiceChip(
                            avatar: Icon(
                              c.$3,
                              size: 14,
                              color: category == c.$1
                                  ? AppTokens.primary
                                  : AppTokens.textMuted,
                            ),
                            label: Text(
                              c.$2,
                              style: const TextStyle(fontSize: 11),
                            ),
                            selected: category == c.$1,
                            selectedColor: AppTokens.primarySoft,
                            onSelected: submitting
                                ? null
                                : (_) => setSheetState(() => category = c.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s3),
                    if (category == 'FUEL' && _fuelTypes.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        key: ValueKey('fuel_$selectedFuelCode'),
                        initialValue: _fuelTypes
                                .any((f) => f.code == selectedFuelCode)
                            ? selectedFuelCode
                            : _fuelTypes.first.code,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Jenis BBM (Auto-Hitung Liter)',
                        ),
                        items: _fuelTypes
                            .map(
                              (f) => DropdownMenuItem(
                                value: f.code,
                                child: Text(
                                  f.pricePerLiter > 0
                                      ? '${f.label} (${_rupiah.format(f.pricePerLiter)}/L)'
                                      : f.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: submitting
                            ? null
                            : (v) => setSheetState(() {
                                  selectedFuelCode = v ?? '';
                                  litersManual = false;
                                  recalcLiters();
                                }),
                      ),
                      const SizedBox(height: AppTokens.s2),
                    ],
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: amountCtrl,
                            keyboardType: TextInputType.number,
                            onChanged: (_) {
                              if (category == 'FUEL' && !litersManual) {
                                setSheetState(recalcLiters);
                              }
                            },
                            decoration: const InputDecoration(
                              labelText: 'Nominal (Rp) *',
                              hintText: 'Contoh: 150000',
                            ),
                          ),
                        ),
                        if (category == 'FUEL') ...[
                          const SizedBox(width: AppTokens.s2),
                          Expanded(
                            child: TextField(
                              controller: litersCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              onChanged: (_) => litersManual = true,
                              decoration: const InputDecoration(
                                labelText: 'Liter',
                                hintText: '15.5',
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (category == 'FUEL') ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeThumbColor: AppTokens.primary,
                        title: const Text(
                          'Isi Penuh (Full Tank)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                        subtitle: const Text(
                          'Aktifkan untuk analitik efisiensi Full-to-Full',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTokens.textSecondary,
                          ),
                        ),
                        value: isFullTank,
                        onChanged: submitting
                            ? null
                            : (v) => setSheetState(() => isFullTank = v),
                      ),
                    ],
                    const SizedBox(height: AppTokens.s2),
                    TextField(
                      controller: merchantCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Nama SPBU / Bengkel / Merchant',
                        hintText: 'Contoh: SPBU Pertamina 34-40122',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan Singkat',
                        hintText: 'Contoh: Tambal ban belakang kiri di Tol Cipali',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Row(
                      children: [
                        const Text(
                          'Beban Biaya:',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTokens.textSecondary,
                          ),
                        ),
                        const SizedBox(width: AppTokens.s2),
                        ChoiceChip(
                          label: const Text('Perusahaan',
                              style: TextStyle(fontSize: 11)),
                          selected: billedTo == 'COMPANY',
                          selectedColor: AppTokens.primarySoft,
                          onSelected: (_) =>
                              setSheetState(() => billedTo = 'COMPANY'),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('Pribadi',
                              style: TextStyle(fontSize: 11)),
                          selected: billedTo == 'PERSONAL',
                          selectedColor: AppTokens.dueSoonSoft,
                          onSelected: (_) =>
                              setSheetState(() => billedTo = 'PERSONAL'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s3),
                    // Foto Nota Upload Section
                    Container(
                      padding: const EdgeInsets.all(AppTokens.s3),
                      decoration: BoxDecoration(
                        color: AppTokens.subtle,
                        borderRadius: BorderRadius.circular(AppTokens.rMd),
                        border: Border.all(
                          color: uploadedUrl.isNotEmpty
                              ? AppTokens.available
                              : AppTokens.border,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Icon(
                                uploadedUrl.isNotEmpty
                                    ? Icons.check_circle_rounded
                                    : Icons.photo_camera_outlined,
                                size: 18,
                                color: uploadedUrl.isNotEmpty
                                    ? AppTokens.available
                                    : AppTokens.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  uploading
                                      ? 'Mengunggah foto nota ke server...'
                                      : uploadedUrl.isNotEmpty
                                          ? 'Foto nota tersimpan di server'
                                          : 'Foto Nota Wajib (JPG / PNG / WEBP)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppTokens.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (localPreviewBytes != null) ...[
                            const SizedBox(height: AppTokens.s2),
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppTokens.rSm),
                              child: Image.memory(
                                localPreviewBytes!,
                                height: 150,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ] else if (uploadedUrl.isNotEmpty) ...[
                            const SizedBox(height: AppTokens.s2),
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppTokens.rSm),
                              child: Image.network(
                                api.resolveServerMediaUrl(uploadedUrl),
                                height: 150,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  height: 80,
                                  color: AppTokens.outOfServiceSoft,
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'Pratinjau tidak tersedia',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: AppTokens.s2),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: uploading || submitting
                                      ? null
                                      : () => pickAndUpload(
                                            ImageSource.camera,
                                            setSheetState,
                                          ),
                                  icon: const Icon(Icons.camera_alt_rounded,
                                      size: 16),
                                  label: const Text('Kamera'),
                                ),
                              ),
                              const SizedBox(width: AppTokens.s2),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: uploading || submitting
                                      ? null
                                      : () => pickAndUpload(
                                            ImageSource.gallery,
                                            setSheetState,
                                          ),
                                  icon: const Icon(Icons.photo_library_outlined,
                                      size: 16),
                                  label: const Text('Galeri'),
                                ),
                              ),
                            ],
                          ),
                        ],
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
                      onPressed: uploading || submitting
                          ? null
                          : () async {
                              final amount =
                                  double.tryParse(amountCtrl.text.trim()) ?? 0;
                              if (amount <= 0) {
                                setSheetState(
                                  () => sheetErr = 'Nominal biaya wajib > 0.',
                                );
                                return;
                              }
                              if (uploadedUrl.isEmpty &&
                                  (isEdit || localPreviewBytes == null)) {
                                setSheetState(
                                  () => sheetErr =
                                      'Wajib unggah foto nota terlebih dahulu.',
                                );
                                return;
                              }
                              final liters =
                                  double.tryParse(litersCtrl.text.trim());
                              final unitPrice = selectedFuelPrice() > 0
                                  ? selectedFuelPrice()
                                  : null;
                              setSheetState(() {
                                submitting = true;
                                sheetErr = null;
                              });

                              Future<void> queueOffline(
                                String tKind,
                                String tId,
                              ) async {
                                final mediaDrafts = <OfflineMediaDraft>[];
                                if (uploadedUrl.isEmpty &&
                                    localPreviewBytes != null) {
                                  final localPath = await OfflineDb.instance
                                      .saveBytesToLocalMedia(
                                    localPreviewBytes!,
                                    localReceiptFilename ?? 'nota.jpg',
                                  );
                                  mediaDrafts.add(
                                    OfflineMediaDraft(
                                      localFilePath: localPath,
                                      category: 'RECEIPT',
                                    ),
                                  );
                                }
                                await ref
                                    .read(offlineSyncProvider.notifier)
                                    .enqueueTransaction(
                                      bookingId:
                                          tKind == 'POOL_BOOKING' ? tId : null,
                                      actionType: 'DRIVER_EXPENSE',
                                      endpoint: '/driver/expenses',
                                      method: 'POST',
                                      payload: <String, dynamic>{
                                        'task_kind': tKind,
                                        if (tKind == 'POOL_BOOKING')
                                          'booking_id': tId,
                                        if (tKind == 'DRIVER_ASSIGNMENT')
                                          'driver_assignment_id': tId,
                                        'expense_category': category,
                                        'amount': amount,
                                        if (category == 'FUEL' &&
                                            liters != null &&
                                            liters > 0)
                                          'liters': liters,
                                        if (category == 'FUEL' &&
                                            selectedFuelCode.isNotEmpty)
                                          'fuel_type_code': selectedFuelCode,
                                        if (category == 'FUEL' &&
                                            unitPrice != null)
                                          'unit_price_per_liter': unitPrice,
                                        'is_full_tank':
                                            category == 'FUEL' && isFullTank,
                                        if (merchantCtrl.text.trim().isNotEmpty)
                                          'merchant_name':
                                              merchantCtrl.text.trim(),
                                        if (descCtrl.text.trim().isNotEmpty)
                                          'description': descCtrl.text.trim(),
                                        if (uploadedUrl.isNotEmpty)
                                          'receipt_image_url': uploadedUrl,
                                        'billed_to': billedTo,
                                      },
                                      media: mediaDrafts,
                                    );
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Tersimpan Offline — akan disinkronkan otomatis saat sinyal kembali.',
                                      ),
                                    ),
                                  );
                                }
                              }

                              try {
                                if (isEdit) {
                                  await api.updateDriverExpense(
                                    expenseId: existing.id,
                                    expenseCategory: category,
                                    amount: amount,
                                    liters: category == 'FUEL' ? liters : 0,
                                    fuelTypeCode: category == 'FUEL' &&
                                            selectedFuelCode.isNotEmpty
                                        ? selectedFuelCode
                                        : null,
                                    unitPricePerLiter: category == 'FUEL'
                                        ? unitPrice
                                        : null,
                                    isFullTank: category == 'FUEL'
                                        ? isFullTank
                                        : false,
                                    merchantName: merchantCtrl.text.trim(),
                                    description: descCtrl.text.trim(),
                                    receiptImageUrl: uploadedUrl,
                                    billedTo: billedTo,
                                  );
                                } else {
                                  if (safeKey == null || safeKey.isEmpty) {
                                    setSheetState(() {
                                      submitting = false;
                                      sheetErr =
                                          'Pilih perjalanan/tugas terlebih dahulu.';
                                    });
                                    return;
                                  }
                                  final split = safeKey.split(':');
                                  final tKind = split[0];
                                  final tId = split[1];
                                  if (uploadedUrl.isEmpty &&
                                      localPreviewBytes != null) {
                                    await queueOffline(tKind, tId);
                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop(true);
                                    }
                                    return;
                                  }
                                  try {
                                    await api.createDriverExpense(
                                      taskKind: tKind,
                                      bookingId:
                                          tKind == 'POOL_BOOKING' ? tId : null,
                                      driverAssignmentId:
                                          tKind == 'DRIVER_ASSIGNMENT'
                                              ? tId
                                              : null,
                                      expenseCategory: category,
                                      amount: amount,
                                      liters:
                                          category == 'FUEL' ? liters : null,
                                      fuelTypeCode: category == 'FUEL' &&
                                              selectedFuelCode.isNotEmpty
                                          ? selectedFuelCode
                                          : null,
                                      unitPricePerLiter: category == 'FUEL'
                                          ? unitPrice
                                          : null,
                                      isFullTank:
                                          category == 'FUEL' && isFullTank,
                                      merchantName: merchantCtrl.text.trim(),
                                      description: descCtrl.text.trim(),
                                      receiptImageUrl: uploadedUrl,
                                      billedTo: billedTo,
                                    );
                                  } on ApiException catch (netErr) {
                                    if (netErr.isNetworkError) {
                                      await queueOffline(tKind, tId);
                                      if (ctx.mounted) {
                                        Navigator.of(ctx).pop(true);
                                      }
                                      return;
                                    }
                                    rethrow;
                                  }
                                }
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
                      icon: const Icon(Icons.save_rounded, size: 18),
                      label: Text(
                        submitting
                            ? 'Menyimpan...'
                            : isEdit
                                ? 'Simpan Perubahan'
                                : 'Kirim Laporan Biaya',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    amountCtrl.dispose();
    litersCtrl.dispose();
    merchantCtrl.dispose();
    descCtrl.dispose();

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.available,
          content: Text(
            isEdit
                ? 'Laporan biaya berhasil diperbarui.'
                : 'Laporan biaya & foto nota tersimpan di server.',
          ),
        ),
      );
      await _load();
    }
  }

  void _showReceiptZoom(String url, String title) {
    final fullUrl = ref.read(poolStationApiProvider).resolveServerMediaUrl(url);
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppTokens.surface,
        insetPadding: const EdgeInsets.all(AppTokens.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s4,
                vertical: AppTokens.s2,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            InteractiveViewer(
              child: Image.network(
                fullUrl,
                height: 360,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox(
                  height: 180,
                  child: Center(child: Text('Gagal memuat foto nota')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feed;
    final api = ref.read(poolStationApiProvider);

    return Scaffold(
      backgroundColor: AppTokens.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTokens.primary,
        foregroundColor: AppTokens.surface,
        onPressed: () => _openExpenseForm(),
        icon: const Icon(Icons.add_a_photo_rounded, size: 19),
        label: const Text(
          'Catat Nota',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: RefreshIndicator(
        color: AppTokens.primary,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            Stack(
              children: [
                Container(
                  height: 52,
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
                        const Text(
                          'Biaya Perjalanan & Foto Nota',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppTokens.s2),
                        Row(
                          children: [
                            Expanded(
                              child: _MiniKpi(
                                label: 'Total Biaya',
                                value: _rupiah.format(feed?.totalAmount ?? 0),
                                color: AppTokens.primary,
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: _MiniKpi(
                                label: 'Jumlah Nota',
                                value: '${feed?.totalCount ?? 0} nota',
                                color: AppTokens.booked,
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: _MiniKpi(
                                label: 'Verifikasi',
                                value: '${feed?.submittedCount ?? 0} antre',
                                color: AppTokens.maintenance,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                AppTokens.s3,
                AppTokens.s4,
                0,
              ),
              child: TextField(
                controller: _searchCtrl,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _load(),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  hintText: 'Cari kode perjalanan (mis. BKG-...)...',
                  suffixIcon: IconButton(
                    tooltip: 'Cari',
                    onPressed: _load,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                AppTokens.s2,
                AppTokens.s4,
                0,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('Semua',
                            style: TextStyle(fontSize: 11)),
                        selected: _categoryFilter.isEmpty,
                        selectedColor: AppTokens.primarySoft,
                        onSelected: (_) {
                          setState(() => _categoryFilter = '');
                          _load();
                        },
                      ),
                    ),
                    for (final c in _kDriverExpenseCategories)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(c.$2,
                              style: const TextStyle(fontSize: 11)),
                          selected: _categoryFilter == c.$1,
                          selectedColor: AppTokens.primarySoft,
                          onSelected: (_) {
                            setState(() => _categoryFilter = c.$1);
                            _load();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppTokens.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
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
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child:
                            CircularProgressIndicator(color: AppTokens.primary),
                      ),
                    )
                  else if (feed == null || feed.items.isEmpty)
                    const AppCard(
                      child: Text(
                        'Belum ada laporan biaya tercatat. Tekan tombol "Catat Nota" untuk melaporkan bensin, tol, tambal ban, dan lainnya beserta foto nota.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (final item in feed.items) ...[
                      AppCard(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: () => _showReceiptZoom(
                                item.receiptImageUrl,
                                '${_expenseCategoryLabel(item.expenseCategory)} · ${item.taskCode}',
                              ),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppTokens.rSm),
                                child: Image.network(
                                  api.resolveServerMediaUrl(
                                    item.receiptImageUrl,
                                  ),
                                  width: 68,
                                  height: 68,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    width: 68,
                                    height: 68,
                                    color: AppTokens.outOfServiceSoft,
                                    child: const Icon(
                                      Icons.receipt_long_rounded,
                                      color: AppTokens.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s3),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        _expenseCategoryIcon(
                                          item.expenseCategory,
                                        ),
                                        size: 14,
                                        color: AppTokens.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          _expenseCategoryLabel(
                                            item.expenseCategory,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w800,
                                            color: AppTokens.textPrimary,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _rupiah.format(item.amount),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                          color: AppTokens.primary,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${item.taskCode} · ${item.taskLabel}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppTokens.textSecondary,
                                    ),
                                  ),
                                  if (item.merchantName != null &&
                                      item.merchantName!.isNotEmpty)
                                    Text(
                                      item.merchantName!,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: AppTokens.textMuted,
                                      ),
                                    ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: item.status == 'VERIFIED'
                                              ? AppTokens.availableSoft
                                              : item.status == 'REJECTED'
                                                  ? AppTokens.overdueSoft
                                                  : AppTokens.dueSoonSoft,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          item.status == 'VERIFIED'
                                              ? 'Terverifikasi'
                                              : item.status == 'REJECTED'
                                                  ? 'Ditolak'
                                                  : 'Menunggu Verifikasi',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: item.status == 'VERIFIED'
                                                ? AppTokens.available
                                                : item.status == 'REJECTED'
                                                    ? AppTokens.overdue
                                                    : AppTokens.maintenance,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      if (item.canEdit)
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                            ),
                                            minimumSize: const Size(0, 28),
                                          ),
                                          onPressed: () => _openExpenseForm(
                                            existing: item,
                                          ),
                                          icon: const Icon(
                                            Icons.edit_outlined,
                                            size: 14,
                                          ),
                                          label: const Text(
                                            'Edit',
                                            style: TextStyle(fontSize: 11),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.s2),
                    ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniKpi extends StatelessWidget {
  const _MiniKpi({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.s2),
      decoration: BoxDecoration(
        color: AppTokens.subtle,
        borderRadius: BorderRadius.circular(AppTokens.rSm),
        border: Border.all(color: AppTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              color: AppTokens.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
