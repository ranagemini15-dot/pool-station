import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/asset_models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/state/session_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';
import '../../shared/widgets/qr_scanner_sheet.dart';

class OpnameScreen extends ConsumerStatefulWidget {
  const OpnameScreen({super.key});

  @override
  ConsumerState<OpnameScreen> createState() => _OpnameScreenState();
}

class _OpnameScreenState extends ConsumerState<OpnameScreen> {
  static const List<String> _foundStatuses = [
    'MATCH',
    'WRONG_LOCATION',
    'WRONG_CUSTODIAN',
    'DAMAGED',
    'MISSING',
  ];

  static const List<String> _conditionStatuses = [
    'GOOD',
    'MINOR_DAMAGE',
    'MAJOR_DAMAGE',
    'UNUSABLE',
  ];

  static const List<String> _erpActions = [
    'NONE',
    'ASSET_TRANSFER',
    'ASSET_RETURN',
    'ASSET_RETIRE',
  ];

  static const List<String> _assetClasses = [
    'ALL',
    'VEHICLE',
    'MACHINERY',
    'IT_DEVICE',
    'EQUIPMENT',
    'FURNITURE',
  ];

  String _activeTab = 'OPNAME'; // OPNAME | REGISTER
  bool _loading = true;
  bool _lookupLoading = false;
  bool _submittingScan = false;
  bool _updatingSession = false;
  String? _errorMsg;

  List<OpnameSessionModel> _sessions = const [];
  String? _selectedSessionId;
  OpnameSessionDetailModel? _sessionDetail;

  List<AssetModel> _assets = const [];
  String _selectedClass = 'ALL';
  final _assetSearchCtrl = TextEditingController();

  final _qrCtrl = TextEditingController();
  final _scanNotesCtrl = TextEditingController();
  AssetModel? _foundAsset;
  String _foundStatus = 'MATCH';
  String _conditionStatus = 'GOOD';
  String _recommendedErpAction = 'NONE';
  bool _autoQueueErpOutbox = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _assetSearchCtrl.dispose();
    _qrCtrl.dispose();
    _scanNotesCtrl.dispose();
    super.dispose();
  }

  String _defaultErpActionFor(String foundStatus) {
    switch (foundStatus) {
      case 'WRONG_LOCATION':
      case 'WRONG_CUSTODIAN':
        return 'ASSET_TRANSFER';
      case 'DAMAGED':
        return 'ASSET_RETURN';
      case 'MISSING':
        return 'ASSET_RETIRE';
      default:
        return 'NONE';
    }
  }

  String _fmtDateTime(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd/MM/yyyy HH:mm').format(dt.toLocal());
  }

  String _fmtCurrency(double amount) {
    return 'Rp ${NumberFormat('#,##0').format(amount.round())}';
  }

  Future<void> _loadAll({String? preferredSessionId}) async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });

    try {
      final api = ref.read(poolStationApiProvider);
      final session = ref.read(sessionProvider);

      List<OpnameSessionModel> sessions = const [];
      List<AssetModel> assets = const [];

      if (session.hasAnyPermission(const ['opname:view', 'opname:execute'])) {
        sessions = await api.getOpnameSessions();
      }
      if (session.hasPermission('asset:view')) {
        assets = await api.getAssets(
          search: _assetSearchCtrl.text.trim(),
          assetClass: _selectedClass == 'ALL' ? null : _selectedClass,
        );
      }

      String? targetId = preferredSessionId ?? _selectedSessionId;
      if (targetId == null || !sessions.any((s) => s.id == targetId)) {
        final openSess = sessions.where((s) => !s.isClosed).firstOrNull;
        targetId = openSess?.id ?? sessions.firstOrNull?.id;
      }

      OpnameSessionDetailModel? detail;
      if (targetId != null &&
          session.hasAnyPermission(const ['opname:view', 'opname:execute'])) {
        try {
          detail = await api.getOpnameSessionDetail(targetId);
        } catch (_) {
          detail = null;
        }
      }

      if (!mounted) return;
      setState(() {
        _sessions = sessions;
        _assets = assets;
        _selectedSessionId = targetId;
        _sessionDetail = detail;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = 'Gagal memuat data opname & aset: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _selectSession(String? sessionId) async {
    if (sessionId == null || sessionId.isEmpty) return;
    setState(() {
      _selectedSessionId = sessionId;
      _errorMsg = null;
    });
    try {
      final detail = await ref
          .read(poolStationApiProvider)
          .getOpnameSessionDetail(sessionId);
      if (!mounted) return;
      setState(() => _sessionDetail = detail);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    }
  }

  Future<void> _lookupAssetByQr([String? overrideQr]) async {
    final code = (overrideQr ?? _qrCtrl.text).trim();
    if (code.isEmpty) {
      setState(() => _errorMsg = 'Masukkan atau pindai kode QR aset dahulu.');
      return;
    }

    setState(() {
      _lookupLoading = true;
      _errorMsg = null;
    });
    try {
      final asset =
          await ref.read(poolStationApiProvider).getAssetByQr(code);
      if (!mounted) return;
      setState(() {
        _foundAsset = asset;
        _conditionStatus = _conditionStatuses.contains(asset.conditionStatus)
            ? asset.conditionStatus
            : 'GOOD';
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _foundAsset = null;
        _errorMsg = e.message;
      });
    } finally {
      if (mounted) setState(() => _lookupLoading = false);
    }
  }

  Future<void> _openQrScanner() async {
    final scanned = await QrScannerSheet.show(
      context,
      initialValue: _qrCtrl.text,
    );
    if (scanned != null && scanned.trim().isNotEmpty) {
      _qrCtrl.text = scanned.trim();
      await _lookupAssetByQr(scanned.trim());
    }
  }

  Future<void> _showCreateSessionDialog() async {
    final titleCtrl = TextEditingController(
      text: 'Stock Opname ${DateFormat('MMM yyyy').format(DateTime.now())}',
    );
    final notesCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Buat Sesi Opname Baru',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Judul Sesi Opname',
                hintText: 'Contoh: Opname Armada Pool HQ',
              ),
            ),
            const SizedBox(height: AppTokens.s3),
            TextField(
              controller: notesCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Catatan (Opsional)',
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
            child: const Text('Buat Sesi'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) {
      titleCtrl.dispose();
      notesCtrl.dispose();
      return;
    }

    final title = titleCtrl.text.trim();
    final notes = notesCtrl.text.trim();
    titleCtrl.dispose();
    notesCtrl.dispose();

    if (title.isEmpty) {
      setState(() => _errorMsg = 'Judul sesi opname wajib diisi.');
      return;
    }

    setState(() {
      _updatingSession = true;
      _errorMsg = null;
    });
    try {
      final created = await ref
          .read(poolStationApiProvider)
          .createOpnameSession(
            title: title,
            notes: notes.isEmpty ? null : notes,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.primary,
          content: Text('Sesi ${created.sessionCode} berhasil dibuat.'),
        ),
      );
      await _loadAll(preferredSessionId: created.id);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _updatingSession = false);
    }
  }

  Future<void> _completeCurrentSession() async {
    final sessionId = _selectedSessionId;
    if (sessionId == null) return;

    setState(() {
      _updatingSession = true;
      _errorMsg = null;
    });
    try {
      await ref
          .read(poolStationApiProvider)
          .updateOpnameSessionStatus(sessionId, 'COMPLETED');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTokens.available,
          content: Text('Sesi opname ditandai COMPLETED.'),
        ),
      );
      await _loadAll(preferredSessionId: sessionId);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _updatingSession = false);
    }
  }

  Future<void> _submitScan() async {
    final sessionId = _selectedSessionId;
    if (sessionId == null) {
      setState(() => _errorMsg = 'Pilih atau buat sesi opname terlebih dahulu.');
      return;
    }
    final qr = _qrCtrl.text.trim();
    if (_foundAsset == null && qr.isEmpty) {
      setState(() => _errorMsg = 'Pindai atau masukkan kode QR aset dahulu.');
      return;
    }

    setState(() {
      _submittingScan = true;
      _errorMsg = null;
    });

    try {
      final payload = RecordOpnameScanPayload(
        assetId: _foundAsset?.id,
        qrCode: qr.isNotEmpty ? qr : _foundAsset?.qrCode,
        foundStatus: _foundStatus,
        conditionStatus: _conditionStatus,
        recommendedErpAction: _recommendedErpAction,
        autoQueueErpOutbox:
            _autoQueueErpOutbox && _recommendedErpAction != 'NONE',
        notes: _scanNotesCtrl.text.trim(),
      );

      final recorded = await ref
          .read(poolStationApiProvider)
          .recordOpnameScan(sessionId, payload);
      if (!mounted) return;

      _qrCtrl.clear();
      _scanNotesCtrl.clear();
      setState(() {
        _foundAsset = null;
        _foundStatus = 'MATCH';
        _conditionStatus = 'GOOD';
        _recommendedErpAction = 'NONE';
        _autoQueueErpOutbox = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.available,
          content: Text(
            'Scan ${recorded.assetCode} (${recorded.foundStatus}) tersimpan.',
          ),
        ),
      );
      await _selectSession(sessionId);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _submittingScan = false);
    }
  }

  void _pickAssetForOpname(AssetModel asset) {
    setState(() {
      _activeTab = 'OPNAME';
      _qrCtrl.text = asset.qrCode;
      _foundAsset = asset;
      _conditionStatus = _conditionStatuses.contains(asset.conditionStatus)
          ? asset.conditionStatus
          : 'GOOD';
      _errorMsg = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final canExecute = session.hasPermission('opname:execute');
    final canCreateSession =
        session.hasAnyPermission(const ['asset:manage', 'opname:execute']);

    final safeSessionId =
        _sessions.any((s) => s.id == _selectedSessionId) ? _selectedSessionId : null;
    final activeSession = _sessionDetail?.session ??
        _sessions.where((s) => s.id == safeSessionId).firstOrNull;
    final isClosed = activeSession?.isClosed ?? false;

    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: () => _loadAll(),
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
                        child: _OpnameModeTab(
                          label: 'Scan Opname QR',
                          icon: Icons.qr_code_scanner_rounded,
                          selected: _activeTab == 'OPNAME',
                          onTap: () => setState(() => _activeTab = 'OPNAME'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _OpnameModeTab(
                          label: 'Register Aset (${_assets.length})',
                          icon: Icons.inventory_2_outlined,
                          selected: _activeTab == 'REGISTER',
                          onTap: () => setState(() => _activeTab = 'REGISTER'),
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
                        fontSize: 12,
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
                else if (_activeTab == 'OPNAME')
                  ..._buildOpnameTab(
                    safeSessionId: safeSessionId,
                    activeSession: activeSession,
                    isClosed: isClosed,
                    canExecute: canExecute,
                    canCreateSession: canCreateSession,
                  )
                else
                  ..._buildRegisterTab(canExecute: canExecute),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildOpnameTab({
    required String? safeSessionId,
    required OpnameSessionModel? activeSession,
    required bool isClosed,
    required bool canExecute,
    required bool canCreateSession,
  }) {
    final detail = _sessionDetail;

    return [
      // Kartu Sesi Opname
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sesi Stock Opname',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                ),
                if (canCreateSession)
                  TextButton.icon(
                    onPressed: _updatingSession ? null : _showCreateSessionDialog,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Sesi Baru', style: TextStyle(fontSize: 12)),
                  ),
              ],
            ),
            if (_sessions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppTokens.s2),
                child: Text(
                  'Belum ada sesi stock opname. Ketuk "+ Sesi Baru" untuk memulai.',
                  style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
                ),
              )
            else ...[
              const SizedBox(height: AppTokens.s2),
              DropdownButtonFormField<String>(
                key: ValueKey('opn_sess_$safeSessionId'),
                initialValue: safeSessionId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Pilih Sesi Aktif',
                ),
                items: _sessions
                    .map(
                      (s) => DropdownMenuItem(
                        value: s.id,
                        child: Text(
                          '${s.sessionCode} — ${s.title} (${s.status})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: _selectSession,
              ),
              if (detail != null) ...[
                const SizedBox(height: AppTokens.s3),
                Row(
                  children: [
                    _KpiMini(
                      label: 'Total Scan',
                      value: '${detail.totalScanned}',
                      color: AppTokens.primary,
                      bg: AppTokens.primarySoft,
                    ),
                    const SizedBox(width: AppTokens.s2),
                    _KpiMini(
                      label: 'Cocok',
                      value: '${detail.matchedCount}',
                      color: AppTokens.available,
                      bg: AppTokens.availableSoft,
                    ),
                    const SizedBox(width: AppTokens.s2),
                    _KpiMini(
                      label: 'Temuan',
                      value: '${detail.exceptionCount}',
                      color: detail.exceptionCount > 0
                          ? AppTokens.maintenance
                          : AppTokens.outOfService,
                      bg: detail.exceptionCount > 0
                          ? AppTokens.maintenanceSoft
                          : AppTokens.outOfServiceSoft,
                    ),
                  ],
                ),
                if (canCreateSession && !isClosed) ...[
                  const SizedBox(height: AppTokens.s3),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed:
                          _updatingSession ? null : _completeCurrentSession,
                      icon: const Icon(Icons.task_alt_rounded, size: 16),
                      label: const Text(
                        'Tutup Sesi (COMPLETED)',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),

      const SizedBox(height: AppTokens.s4),

      // Form Scan QR Opname
      if (activeSession != null && canExecute && !isClosed)
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Scan & Catat Kondisi Aset',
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
                    child: TextField(
                      controller: _qrCtrl,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _lookupAssetByQr(),
                      decoration: const InputDecoration(
                        labelText: 'Kode QR Aset',
                        hintText: 'Contoh: QR-AST-VEH-001',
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
                      onPressed: _openQrScanner,
                      tooltip: 'Scan QR Kamera',
                      icon: const Icon(
                        Icons.qr_code_scanner_rounded,
                        color: AppTokens.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  FilledButton(
                    onPressed: _lookupLoading ? null : () => _lookupAssetByQr(),
                    child: Text(_lookupLoading ? '...' : 'Cek'),
                  ),
                ],
              ),

              if (_foundAsset != null) ...[
                const SizedBox(height: AppTokens.s3),
                Container(
                  padding: const EdgeInsets.all(AppTokens.s3),
                  decoration: BoxDecoration(
                    color: AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(AppTokens.rSm),
                    border: Border.all(
                      color: AppTokens.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${_foundAsset!.assetCode} — ${_foundAsset!.name}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTokens.primary,
                              ),
                            ),
                          ),
                          AppStatusChip(status: _foundAsset!.operationalStatus),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Kelas: ${_foundAsset!.assetClass} · Kondisi: ${_foundAsset!.conditionStatus}'
                        '${_foundAsset!.isErpLinked ? " · ERP Linked" : ""}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: AppTokens.s3),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('fs_$_foundStatus'),
                      initialValue: _foundStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Status Temuan',
                      ),
                      items: _foundStatuses
                          .map(
                            (v) => DropdownMenuItem(
                              value: v,
                              child: Text(v, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() {
                          _foundStatus = v;
                          _recommendedErpAction = _defaultErpActionFor(v);
                          if (_recommendedErpAction == 'NONE') {
                            _autoQueueErpOutbox = false;
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey('cs_$_conditionStatus'),
                      initialValue: _conditionStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kondisi Fisik',
                      ),
                      items: _conditionStatuses
                          .map(
                            (v) => DropdownMenuItem(
                              value: v,
                              child: Text(v, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _conditionStatus = v);
                      },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: AppTokens.s3),
              DropdownButtonFormField<String>(
                key: ValueKey('erp_$_recommendedErpAction'),
                initialValue: _recommendedErpAction,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Rekomendasi Aksi ERP',
                ),
                items: _erpActions
                    .map(
                      (v) => DropdownMenuItem(
                        value: v,
                        child: Text(v, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    _recommendedErpAction = v;
                    if (v == 'NONE') _autoQueueErpOutbox = false;
                  });
                },
              ),

              if (_recommendedErpAction != 'NONE') ...[
                const SizedBox(height: AppTokens.s2),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _autoQueueErpOutbox,
                  activeTrackColor: AppTokens.primary,
                  onChanged: (v) => setState(() => _autoQueueErpOutbox = v),
                  title: const Text(
                    'Otomatis antrekan ke sys_erp_outbox',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Kirim perintah $_recommendedErpAction ke antrean ERP',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTokens.textSecondary,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: AppTokens.s2),
              TextField(
                controller: _scanNotesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Catatan Lapangan (Opsional)',
                ),
              ),
              const SizedBox(height: AppTokens.s3),
              FilledButton.icon(
                onPressed: _submittingScan ? null : _submitScan,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(
                  _submittingScan ? 'Menyimpan...' : 'Simpan Hasil Scan QR',
                ),
              ),
            ],
          ),
        ),

      const SizedBox(height: AppTokens.s4),

      // Riwayat Scan Sesi Ini
      Row(
        children: [
          const Expanded(
            child: Text(
              'Riwayat Scan Sesi Ini',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTokens.textPrimary,
              ),
            ),
          ),
          if (detail != null)
            Text(
              '${detail.scans.length} item',
              style: const TextStyle(
                fontSize: 12,
                color: AppTokens.textSecondary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
      const SizedBox(height: AppTokens.s2),

      if (detail == null || detail.scans.isEmpty)
        const AppCard(
          child: Text(
            'Belum ada aset yang dipindai pada sesi ini.',
            style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
          ),
        )
      else
        for (final sc in detail.scans)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.s2),
            child: AppCard(
              padding: const EdgeInsets.all(AppTokens.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${sc.assetCode} — ${sc.assetName}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: sc.foundStatus == 'MATCH'
                              ? AppTokens.availableSoft
                              : AppTokens.maintenanceSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          sc.foundStatus,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: sc.foundStatus == 'MATCH'
                                ? AppTokens.available
                                : AppTokens.maintenance,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Kondisi: ${sc.conditionStatus} · ERP: ${sc.recommendedErpAction} · ${_fmtDateTime(sc.scannedAt)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTokens.textSecondary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (sc.notes != null && sc.notes!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      sc.notes!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
    ];
  }

  List<Widget> _buildRegisterTab({required bool canExecute}) {
    return [
      AppCard(
        padding: const EdgeInsets.all(AppTokens.s3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _assetSearchCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _loadAll(),
                    decoration: const InputDecoration(
                      labelText: 'Cari Kode / Nama / QR Aset',
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppTokens.textMuted,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                FilledButton(
                  onPressed: () => _loadAll(),
                  child: const Text('Cari'),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.s2),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final cls in _assetClasses)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(cls),
                        selected: _selectedClass == cls,
                        onSelected: (_) {
                          setState(() => _selectedClass = cls);
                          _loadAll();
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppTokens.s3),

      if (_assets.isEmpty)
        const AppCard(
          child: Text(
            'Tidak ada aset ditemukan untuk filter ini.',
            style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
          ),
        )
      else
        for (final asset in _assets)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.s2),
            child: AppCard(
              padding: const EdgeInsets.all(AppTokens.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${asset.assetCode} — ${asset.name}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'QR: ${asset.qrCode} · ${asset.assetClass}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTokens.textSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppStatusChip(status: asset.operationalStatus),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Kondisi: ${asset.conditionStatus}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                      if (asset.bookValue > 0)
                        Text(
                          'NBV: ${_fmtCurrency(asset.bookValue)}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTokens.textPrimary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      if (asset.isErpLinked)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTokens.primarySoft,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'ERP ass_mstr',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (canExecute) ...[
                    const SizedBox(height: AppTokens.s2),
                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: () => _pickAssetForOpname(asset),
                        icon: const Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 15,
                        ),
                        label: const Text(
                          'Scan di Opname',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
    ];
  }
}

class _OpnameModeTab extends StatelessWidget {
  const _OpnameModeTab({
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
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        selected ? AppTokens.surface : AppTokens.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiMini extends StatelessWidget {
  const _KpiMini({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.s2,
          vertical: AppTokens.s2,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTokens.rSm),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppTokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
