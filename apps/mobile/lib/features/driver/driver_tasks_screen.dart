import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/sop_workflow_models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/services/active_trip_service.dart';
import '../../core/services/driver_gps_tracker_service.dart';
import '../../core/services/driver_notification_provider.dart';
import '../../core/state/session_provider.dart';
import '../../core/storage/offline_db.dart';
import '../../core/sync/offline_sync_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';
import '../../shared/widgets/car_damage_pin_pad.dart';
import '../../shared/widgets/guided_camera_capture_sheet.dart';
import '../../shared/widgets/postflight_mel_selector.dart';
import '../../shared/widgets/preflight_context_banner.dart';
import 'driver_appeal_sheet.dart';
import 'driver_gate_pass_sheet.dart';
import 'driver_task_detail_sheet.dart';

const List<(String, String)> _kIssueCategories = [
  ('MECHANICAL', 'Mesin / Rem / Kaki-kaki'),
  ('TIRE', 'Ban / Velg'),
  ('BODY', 'Bodi / Kaca / Lampu'),
  ('ELECTRICAL', 'Kelistrikan / AC / Aki'),
  ('INTERIOR', 'Interior / Kebersihan'),
  ('OTHER', 'Lainnya'),
];

const List<(String, String)> _kIssuePriorities = [
  ('LOW', 'Rendah'),
  ('MEDIUM', 'Sedang'),
  ('HIGH', 'Tinggi'),
  ('CRITICAL', 'Kritis'),
];

const List<(String, String)> _kExpenseTypes = [
  ('FUEL', 'BBM'),
  ('ETOLL', 'E-Toll'),
  ('PARKING', 'Parkir'),
  ('WASH', 'Cuci Unit'),
  ('OTHER', 'Lainnya'),
];

class DriverTasksScreen extends ConsumerStatefulWidget {
  const DriverTasksScreen({super.key});

  @override
  ConsumerState<DriverTasksScreen> createState() => _DriverTasksScreenState();
}

class _DriverTasksScreenState extends ConsumerState<DriverTasksScreen> {
  bool _loading = true;
  String? _error;
  List<SopWorkflowModel> _workflows = const [];
  List<DriverAssignmentModel> _assignments = const [];
  DriverJobHistoryResponse _history = const DriverJobHistoryResponse(
    summary: DriverJobHistorySummary(),
    items: [],
  );
  String _tasksView = 'ACTIVE'; // ACTIVE | HISTORY
  String _historyFilter = 'ALL'; // ALL | COMPLETED | CANCELLED
  SopComplianceSummaryModel? _compliance;
  final ImagePicker _picker = ImagePicker();
  Timer? _countdownTimer;
  String? _updatingAssignmentId;
  String? _ackingTaskId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _syncCountdownTimer(List<SopWorkflowModel> workflows) {
    final hasPendingKey = workflows.any(
      (w) => w.gateReturnedAt != null && w.keysReturnedAt == null,
    );
    if (hasPendingKey && _countdownTimer == null) {
      _countdownTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    } else if (!hasPendingKey && _countdownTimer != null) {
      _countdownTimer?.cancel();
      _countdownTimer = null;
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(poolStationApiProvider);
      final session = ref.read(sessionProvider);
      final isAdminViewer =
          session.role == AppRole.adminGa || session.role == AppRole.superAdmin;

      // Parallel fetch tanpa N+1: tugas supir (1 query), penugasan non-pool, & kepatuhan GPS.
      final tasksFuture =
          api.getSopDriverTasks(includeAllForAdmin: isAdminViewer);
      final assignmentsFuture = api
          .getDriverAssignments(mine: !isAdminViewer)
          .catchError((_) => <DriverAssignmentModel>[]);
      final complianceFuture = api
          .getSopUserCompliance(session.userId)
          .then<SopComplianceSummaryModel?>((v) => v)
          .catchError((_) => null);
      final historyFuture = api
          .getDriverJobHistory(status: 'ALL', limit: 60)
          .catchError(
            (_) => const DriverJobHistoryResponse(
              summary: DriverJobHistorySummary(),
              items: [],
            ),
          );

      final results = await Future.wait<dynamic>([
        tasksFuture,
        assignmentsFuture,
        complianceFuture,
        historyFuture,
      ]);

      final loaded = results[0] as List<SopWorkflowModel>;
      final allAssignments = results[1] as List<DriverAssignmentModel>;
      final activeAssignments =
          allAssignments.where((a) => a.isActive).toList();
      final comp = results[2] as SopComplianceSummaryModel?;
      final history = results[3] as DriverJobHistoryResponse;

      // Sinkronisasi Timer Perjalanan Persisten (tetap berjalan walau aplikasi ditutup berjam-jam / berhari-hari).
      await ref.read(activeTripProvider.notifier).syncFromBackend(
            workflows: loaded,
            assignments: activeAssignments,
          );

      // Sinkronisasi Auto-Start / Auto-Stop GPS Foreground Service sesuai kebijakan 3 lapis Admin
      if (!isAdminViewer) {
        final onTrip = loaded.where((w) => w.isOnTrip).firstOrNull;
        final tracker = ref.read(driverGpsTrackerProvider.notifier);
        if (onTrip != null) {
          await tracker.startForTrip(
            bookingId: onTrip.bookingId,
            bookingCode: onTrip.bookingCode,
            plateNumber: onTrip.plateNumber,
            vehicleId: onTrip.vehicleId,
            driverMode: onTrip.driverMode,
          );
        } else if (ref.read(driverGpsTrackerProvider).isTracking) {
          await tracker.stopTracking(
            reason: 'Mobil sudah masuk gerbang · GPS otomatis berhenti',
          );
        }
      }

      if (!mounted) return;
      _syncCountdownTimer(loaded);
      ref.read(driverNotificationProvider.notifier).refreshNow();
      setState(() {
        _workflows = loaded;
        _assignments = activeAssignments;
        _history = history;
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

  Future<String?> _captureGuidedWatermarkedPhoto({
    required String slotKey,
    required String plateNumber,
  }) {
    final gps = ref.read(driverGpsTrackerProvider);
    return showGuidedCameraCaptureSheet(
      context,
      slotKey: slotKey,
      plateNumber: plateNumber,
      latitude: gps.lastLat,
      longitude: gps.lastLon,
    );
  }

  String _formatElapsedMmSs(DateTime openedAt) {
    final secs = DateTime.now().difference(openedAt).inSeconds;
    final safe = secs < 0 ? 0 : secs;
    final mm = (safe ~/ 60).toString().padLeft(2, '0');
    final ss = (safe % 60).toString().padLeft(2, '0');
    return '$mm:$ss';
  }

  Widget _buildPreflightTimerPill(DateTime openedAt) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppTokens.primarySoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTokens.primary.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.timer_outlined, size: 13, color: AppTokens.primary),
          const SizedBox(width: 4),
          Text(
            _formatElapsedMmSs(openedAt),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AppTokens.primary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDraftRestoredBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: AppTokens.s2),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s3,
        vertical: AppTokens.s2,
      ),
      decoration: BoxDecoration(
        color: AppTokens.primarySoft,
        borderRadius: BorderRadius.circular(AppTokens.rSm),
        border: Border.all(color: AppTokens.primary.withValues(alpha: 0.35)),
      ),
      child: const Row(
        children: [
          Icon(Icons.restore_rounded, size: 16, color: AppTokens.primary),
          SizedBox(width: 6),
          Expanded(
            child: Text(
              'Draft otomatis dipulihkan dari memori lokal (aman jika HP sempat mati).',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTokens.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveWizardDraft({
    required String draftKey,
    required String taskKind,
    required String taskId,
    required String phase,
    required Map<String, dynamic> fields,
    required Map<String, String> photoPaths,
  }) async {
    try {
      await OfflineDb.instance.saveFormDraft(
        draftKey: draftKey,
        taskKind: taskKind,
        taskId: taskId,
        phase: phase,
        payload: {
          ...fields,
          'photo_paths': photoPaths,
        },
      );
    } catch (_) {}
  }

  Future<String?> _persistDraftSlotPhoto(
    String draftKey,
    String slot,
    String dataUrl,
  ) async {
    try {
      final isPng = dataUrl.trim().toLowerCase().startsWith('data:image/png');
      final ext = isPng ? 'png' : 'jpg';
      return await OfflineDb.persistDataUrlToAppDocsDeterministic(
        dataUrl,
        filename: '${draftKey}_$slot.$ext',
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _clearWizardDraft(
    String draftKey,
    Map<String, String> photoPaths,
  ) async {
    try {
      await OfflineDb.instance.deleteFormDraft(
        draftKey,
        localPhotoPaths: photoPaths.values.toList(),
      );
    } catch (_) {}
  }

  Future<List<String>> _uploadAssignmentInspectionPhotos({
    required DriverAssignmentModel assignment,
    required Map<String, String> sidePhotos,
    required String phase, // START | END
  }) async {
    final api = ref.read(poolStationApiProvider);
    final urls = <String>[];
    for (final slot in const [
      'FRONT',
      'LEFT',
      'BACK',
      'RIGHT',
      'ODOMETER_FUEL',
    ]) {
      final raw = sidePhotos[slot];
      if (raw == null || raw.isEmpty) continue;
      final isPng = raw.trim().toLowerCase().startsWith('data:image/png');
      final ext = isPng ? 'png' : 'jpg';
      final comma = raw.indexOf(',');
      final b64 = comma >= 0 ? raw.substring(comma + 1) : raw;
      final bytes = base64Decode(b64);
      final url = await api.uploadMediaBytes(
        bytes: bytes,
        filename: '${phase.toLowerCase()}_${slot.toLowerCase()}.$ext',
        category: 'inspections',
        driverAssignmentId: assignment.id,
        tripCode: assignment.assignmentCode,
        expenseCategory: '${phase}_$slot',
      );
      urls.add(url);
    }
    return urls;
  }

  Future<void> _updateAssignmentStatus(
    DriverAssignmentModel assignment,
    String nextStatus, {
    int? odometerKm,
    int? fuelLevelPct,
    String? notes,
    Map<String, bool>? documentChecklist,
    List<String>? photoUrls,
    bool? readyConfirmed,
    int? preflightDurationSec,
    bool? preflightDeclaration,
    List<String>? acknowledgedOpenIssueIds,
    String? driverClearanceStatus,
    List<DamagePinModel>? preflightDamagePins,
    List<DamagePinModel>? postflightDamagePins,
  }) async {
    setState(() => _updatingAssignmentId = assignment.id);
    try {
      await ref.read(poolStationApiProvider).updateDriverAssignmentStatus(
            assignmentId: assignment.id,
            status: nextStatus,
            odometerKm: odometerKm,
            fuelLevelPct: fuelLevelPct,
            notes: notes,
            documentChecklist: documentChecklist,
            photoUrls: photoUrls,
            readyConfirmed: readyConfirmed,
            preflightDurationSec: preflightDurationSec,
            preflightDeclaration: preflightDeclaration,
            acknowledgedOpenIssueIds: acknowledgedOpenIssueIds,
            driverClearanceStatus: driverClearanceStatus,
            preflightDamagePins: preflightDamagePins,
            postflightDamagePins: postflightDamagePins,
          );
      if (nextStatus == 'IN_PROGRESS') {
        await ref
            .read(activeTripProvider.notifier)
            .recordAssignmentStarted(assignment);
      } else if (nextStatus == 'COMPLETED') {
        await ref
            .read(activeTripProvider.notifier)
            .stopTrip('DRIVER_ASSIGNMENT', assignment.id);
      }
      if (!mounted) return;
      final clearanceMsg = driverClearanceStatus == 'NO_GO'
          ? 'Status NO GO tercatat — penugasan ditutup & ditandai perlu tindak lanjut kritis GA.'
          : driverClearanceStatus == 'GO_WITH_DEFECT'
              ? 'Penugasan ${assignment.assignmentCode} ditutup dengan catatan defect — timer berhenti.'
              : 'Penugasan ${assignment.assignmentCode} ditutup — 5 foto akhir tersimpan & timer berhenti.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: driverClearanceStatus == 'NO_GO'
              ? AppTokens.overdue
              : driverClearanceStatus == 'GO_WITH_DEFECT'
                  ? AppTokens.maintenance
                  : AppTokens.available,
          content: Text(
            nextStatus == 'IN_PROGRESS'
                ? 'Tugas ${assignment.assignmentCode} dimulai — tunjukkan QR Gate Pass ke Pos Security!'
                : clearanceMsg,
          ),
        ),
      );
      await _load();
      if (nextStatus == 'IN_PROGRESS' && mounted) {
        final refreshed = _assignments
                .where((a) => a.id == assignment.id)
                .firstOrNull ??
            assignment;
        _showAssignmentQrSheet(refreshed);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppTokens.overdue, content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _updatingAssignmentId = null);
    }
  }

  Future<void> _confirmStartAssignmentWithChecklist(
    DriverAssignmentModel assignment,
  ) async {
    final draftKey = 'PRE_ASG_${assignment.id}';
    final openedAt = DateTime.now();
    final docChecklist = <String, bool>{
      'DOC_STNK': false,
      'DOC_SIM': false,
      'DOC_KEYS_CARDS': false,
      'DOC_PICKUP_CONFIRMED': false,
    };
    const docLabels = <(String, String)>[
      ('DOC_STNK', 'STNK asli & pajak kendaraan aktif'),
      ('DOC_SIM', 'SIM aktif & kondisi fisik fit mengemudi'),
      ('DOC_KEYS_CARDS', 'Kunci, perlengkapan & E-Toll / BBM siap'),
      ('DOC_PICKUP_CONFIRMED', 'Titik jemput, tujuan & pejabat sudah dikonfirmasi'),
    ];
    final vehicleChecklist = <String, bool>{
      'VEH_TIRES': false,
      'VEH_BRAKES': false,
      'VEH_LIGHTS': false,
      'VEH_WIPERS': false,
      'VEH_EMERGENCY_KIT': false,
    };
    const vehicleLabels = <(String, String)>[
      ('VEH_TIRES', 'Ban & tekanan angin dalam kondisi baik'),
      ('VEH_BRAKES', 'Rem & kemudi berfungsi normal'),
      ('VEH_LIGHTS', 'Lampu utama, rem & sein menyala baik'),
      ('VEH_WIPERS', 'Wiper, spion & klakson berfungsi normal'),
      ('VEH_EMERGENCY_KIT', 'AC, ban serep & dongkrak tersedia'),
    ];
    final odoCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final sidePhotos = <String, String>{};
    final draftPhotoPaths = <String, String>{};
    final newPins = <DamagePinModel>[];
    final verifiedIssueIds = <String>{};
    PreflightContextModel preflightCtx = PreflightContextModel.empty;
    bool openDefectsAcked = false;
    String? verifyingIssueId;
    bool contextRequested = false;
    bool draftRestored = false;
    double fuelPct = 80;
    int step = 0; // 0 = Dokumen, 1 = 5 Foto + Odo + BBM + Catatan
    bool readyConfirmed = false;
    bool submitting = false;
    String? sheetErr;
    Timer? elapsedTimer;

    // Pulihkan draft lokal SQLite sebelum membuka sheet (tahan HP mati baterai)
    final savedDraft = await OfflineDb.instance.loadFormDraft(draftKey);
    if (savedDraft != null) {
      draftRestored = true;
      odoCtrl.text = (savedDraft['odometer'] ?? '').toString();
      notesCtrl.text = (savedDraft['notes'] ?? '').toString();
      final f = savedDraft['fuel_pct'];
      if (f is num) fuelPct = f.toDouble().clamp(0, 100);
      final dc = savedDraft['doc_checklist'];
      if (dc is Map) {
        for (final k in docChecklist.keys) {
          if (dc[k] is bool) docChecklist[k] = dc[k] as bool;
        }
      }
      final vc = savedDraft['veh_checklist'];
      if (vc is Map) {
        for (final k in vehicleChecklist.keys) {
          if (vc[k] is bool) vehicleChecklist[k] = vc[k] as bool;
        }
      }
      final rp = savedDraft['damage_pins'];
      if (rp is List) {
        for (final item in rp.whereType<Map>()) {
          newPins.add(
            DamagePinModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      final rawPaths = savedDraft['photo_paths'];
      if (rawPaths is Map) {
        for (final e in rawPaths.entries) {
          final path = e.value?.toString() ?? '';
          final dataUrl = await OfflineDb.readLocalFileAsDataUrl(path);
          if (dataUrl != null) {
            sidePhotos[e.key.toString()] = dataUrl;
            draftPhotoPaths[e.key.toString()] = path;
          }
        }
      }
    }

    if (!mounted) {
      odoCtrl.dispose();
      notesCtrl.dispose();
      return;
    }

    void persistDraft() {
      unawaited(
        _saveWizardDraft(
          draftKey: draftKey,
          taskKind: 'DRIVER_ASSIGNMENT',
          taskId: assignment.id,
          phase: 'PRE_FLIGHT',
          fields: {
            'odometer': odoCtrl.text.trim(),
            'notes': notesCtrl.text,
            'fuel_pct': fuelPct.round(),
            'doc_checklist': docChecklist,
            'veh_checklist': vehicleChecklist,
            'damage_pins': newPins.map((p) => p.toJson()).toList(),
          },
          photoPaths: draftPhotoPaths,
        ),
      );
    }

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!contextRequested) {
            contextRequested = true;
            elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
              if (ctx.mounted) setSheetState(() {});
            });
            ref
                .read(poolStationApiProvider)
                .getPreflightContext(kind: 'assignment', taskId: assignment.id)
                .then((loadedCtx) {
              if (ctx.mounted) {
                setSheetState(() => preflightCtx = loadedCtx);
              }
            }).catchError((_) {});
          }

          final docsDone = docChecklist.values.where((v) => v).length;
          final docsReady = docsDone == docLabels.length;
          final vehDone = vehicleChecklist.values.where((v) => v).length;
          final vehReady = vehDone == vehicleLabels.length;
          final defectsOk =
              preflightCtx.openDefects.isEmpty || openDefectsAcked;
          final step1Ready = docsReady && vehReady && defectsOk;
          final odoVal = int.tryParse(odoCtrl.text.trim()) ?? 0;
          final requiredKeys = const [
            'FRONT',
            'LEFT',
            'BACK',
            'RIGHT',
            'ODOMETER_FUEL',
          ];
          final photosReady =
              requiredKeys.every((k) => (sidePhotos[k] ?? '').isNotEmpty);
          final notesReady = notesCtrl.text.trim().length >= 3;
          final step2Ready =
              odoVal > 0 && photosReady && notesReady && defectsOk;
          if (!step2Ready && readyConfirmed) {
            readyConfirmed = false;
          }

          final missing = <String>[];
          if (!defectsOk) missing.add('Konfirmasi temuan terbuka pada unit');
          if (odoVal <= 0) missing.add('Odometer awal (> 0 km)');
          if (!photosReady) {
            missing.add('Foto wajib (${sidePhotos.length}/5)');
          }
          if (!notesReady) {
            missing.add('Catatan kondisi awal (min. 3 karakter)');
          }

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
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            step == 0
                                ? 'Langkah 1/2 · Preflight (Dokumen & Unit) — ${assignment.assignmentCode}'
                                : 'Langkah 2/2 · Foto 4 Sisi, Odo & BBM — ${assignment.assignmentCode}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppTokens.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        _buildPreflightTimerPill(openedAt),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${assignment.requesterName} · ${assignment.vehicleNote}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    if (draftRestored) _buildDraftRestoredBanner(),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              color: AppTokens.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              color: step == 1
                                  ? AppTokens.primary
                                  : AppTokens.border,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s3),
                    if (step == 0) ...[
                      if (preflightCtx.openDefects.isNotEmpty) ...[
                        PreflightOpenDefectsBanner(
                          openDefects: preflightCtx.openDefects,
                          acknowledged: openDefectsAcked,
                          disabled: submitting,
                          onToggleAcknowledge: (v) =>
                              setSheetState(() => openDefectsAcked = v),
                        ),
                        const SizedBox(height: AppTokens.s2),
                      ],
                      if (preflightCtx
                          .pendingRepairVerifications.isNotEmpty) ...[
                        PendingRepairVerificationCard(
                          verifications:
                              preflightCtx.pendingRepairVerifications,
                          verifiedIds: verifiedIssueIds,
                          verifyingId: verifyingIssueId,
                          onVerify: (issueId) async {
                            setSheetState(() => verifyingIssueId = issueId);
                            try {
                              await ref
                                  .read(poolStationApiProvider)
                                  .driverVerifyIssue(issueId: issueId);
                              if (ctx.mounted) {
                                setSheetState(() {
                                  verifiedIssueIds.add(issueId);
                                  verifyingIssueId = null;
                                });
                              }
                            } catch (e) {
                              if (ctx.mounted) {
                                setSheetState(() {
                                  verifyingIssueId = null;
                                  sheetErr = 'Gagal verifikasi perbaikan: $e';
                                });
                              }
                            }
                          },
                        ),
                        const SizedBox(height: AppTokens.s2),
                      ],
                      Container(
                        padding: const EdgeInsets.all(AppTokens.s3),
                        decoration: BoxDecoration(
                          color: docsReady
                              ? AppTokens.availableSoft
                              : AppTokens.subtle,
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                          border: Border.all(
                            color: docsReady
                                ? AppTokens.available
                                : AppTokens.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'A. Checklist Kesiapan Dokumen',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppTokens.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$docsDone/${docLabels.length}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: docsReady
                                        ? AppTokens.available
                                        : AppTokens.primary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            for (final d in docLabels)
                              CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                activeColor: AppTokens.primary,
                                value: docChecklist[d.$1] ?? false,
                                onChanged: (v) {
                                  setSheetState(
                                    () => docChecklist[d.$1] = v ?? false,
                                  );
                                  persistDraft();
                                },
                                title: Text(
                                  d.$2,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.s2),
                      Container(
                        padding: const EdgeInsets.all(AppTokens.s3),
                        decoration: BoxDecoration(
                          color: vehReady
                              ? AppTokens.availableSoft
                              : AppTokens.subtle,
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                          border: Border.all(
                            color: vehReady
                                ? AppTokens.available
                                : AppTokens.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'B. Checklist Kesiapan Kendaraan',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: AppTokens.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$vehDone/${vehicleLabels.length}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: vehReady
                                        ? AppTokens.available
                                        : AppTokens.primary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            for (final vItem in vehicleLabels)
                              CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                activeColor: AppTokens.primary,
                                value: vehicleChecklist[vItem.$1] ?? false,
                                onChanged: (v) {
                                  setSheetState(
                                    () =>
                                        vehicleChecklist[vItem.$1] = v ?? false,
                                  );
                                  persistDraft();
                                },
                                title: Text(
                                  vItem.$2,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.s2),
                      const Text(
                        'Setelah semua dokumen & kesiapan kendaraan dipastikan aman, lanjutkan ke pengambilan 5 foto kondisi awal (4 sisi + plat nomor + odometer & BBM bar).',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTokens.textSecondary,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: AppTokens.s4),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Batal'),
                          ),
                          const Spacer(),
                          FilledButton.icon(
                            onPressed: step1Ready
                                ? () => setSheetState(() {
                                      step = 1;
                                      sheetErr = null;
                                    })
                                : null,
                            icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                            label: const Text('Lanjut: Foto 4 Sisi & Odo/BBM'),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: odoCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) {
                                setSheetState(() {});
                                persistDraft();
                              },
                              decoration: const InputDecoration(
                                labelText: 'Odometer Awal (km) *',
                                hintText: 'Contoh: 45200',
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
                            'Indikator BBM Bar Awal',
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
                              fontWeight: FontWeight.w800,
                              color: AppTokens.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _FuelBarIndicator(fuelPct: fuelPct),
                      Slider(
                        value: fuelPct,
                        min: 0,
                        max: 100,
                        divisions: 20,
                        activeColor: AppTokens.primary,
                        onChanged: submitting
                            ? null
                            : (v) {
                                setSheetState(() => fuelPct = v);
                                persistDraft();
                              },
                      ),
                      const SizedBox(height: AppTokens.s2),
                      _FourSidePhotoGrid(
                        title:
                            'Foto Kondisi Awal Wajib (${sidePhotos.length}/5)',
                        includeOdometerSlot: true,
                        photos: sidePhotos,
                        disabled: submitting,
                        onCapture: (slot) async {
                          try {
                            final dataUrl = await _captureGuidedWatermarkedPhoto(
                              slotKey: slot,
                              plateNumber: assignment.vehicleNote,
                            );
                            if (dataUrl != null) {
                              final savedPath = await _persistDraftSlotPhoto(
                                draftKey,
                                slot,
                                dataUrl,
                              );
                              setSheetState(() {
                                sidePhotos[slot] = dataUrl;
                                if (savedPath != null) {
                                  draftPhotoPaths[slot] = savedPath;
                                }
                                sheetErr = null;
                              });
                              persistDraft();
                            }
                          } catch (e) {
                            setSheetState(
                              () => sheetErr = 'Kamera gagal: $e',
                            );
                          }
                        },
                        onRemove: (slot) {
                          final oldPath = draftPhotoPaths.remove(slot);
                          if (oldPath != null) {
                            unawaited(OfflineDb.deleteLocalMediaFile(oldPath));
                          }
                          setSheetState(() => sidePhotos.remove(slot));
                          persistDraft();
                        },
                      ),
                      const SizedBox(height: AppTokens.s3),
                      CarDamagePinPad(
                        existingPins: preflightCtx.existingDamagePins,
                        newPins: newPins,
                        disabled: submitting,
                        onAddPin: (pin) {
                          setSheetState(() => newPins.add(pin));
                          persistDraft();
                        },
                        onRemovePin: (pinId) {
                          setSheetState(
                            () => newPins.removeWhere((p) => p.id == pinId),
                          );
                          persistDraft();
                        },
                      ),
                      const SizedBox(height: AppTokens.s3),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        onChanged: (_) {
                          setSheetState(() {});
                          persistDraft();
                        },
                        decoration: const InputDecoration(
                          labelText: 'Catatan Kondisi Awal (Wajib) *',
                          hintText:
                              'Contoh: Bodi mulus, ban normal, tidak ada baret, siap jalan',
                        ),
                      ),
                      const SizedBox(height: AppTokens.s3),
                      Container(
                        padding: const EdgeInsets.all(AppTokens.s3),
                        decoration: BoxDecoration(
                          color: step2Ready
                              ? AppTokens.availableSoft
                              : AppTokens.dueSoonSoft,
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                          border: Border.all(
                            color: step2Ready
                                ? AppTokens.available
                                : AppTokens.dueSoon.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!step2Ready)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(
                                  'Lengkapi dulu:\n${missing.map((m) => '• $m').join('\n')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTokens.textPrimary,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              activeColor: AppTokens.available,
                              value: readyConfirmed,
                              onChanged: (step2Ready && !submitting)
                                  ? (v) => setSheetState(
                                        () => readyConfirmed = v ?? false,
                                      )
                                  : null,
                              title: const Text(
                                'Pernyataan Kelayakan Jalan: Saya pastikan dokumen, 5 foto kondisi awal (4 sisi + plat + odo/BBM), dan catatan sudah lengkap serta kendaraan layak jalan.',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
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
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: submitting
                                ? null
                                : () => setSheetState(() => step = 0),
                            icon: const Icon(Icons.arrow_back_rounded, size: 16),
                            label: const Text('Kembali'),
                          ),
                          const SizedBox(width: AppTokens.s2),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: (submitting ||
                                      !step2Ready ||
                                      !readyConfirmed)
                                  ? null
                                  : () async {
                                      final durationSec = DateTime.now()
                                          .difference(openedAt)
                                          .inSeconds
                                          .clamp(1, 86400);
                                      final ackIds = preflightCtx.openDefects
                                          .map((d) => d.id)
                                          .toList();
                                      setSheetState(() {
                                        submitting = true;
                                        sheetErr = null;
                                      });
                                      try {
                                        final urls =
                                            await _uploadAssignmentInspectionPhotos(
                                          assignment: assignment,
                                          sidePhotos: sidePhotos,
                                          phase: 'START',
                                        );
                                        await _clearWizardDraft(
                                          draftKey,
                                          draftPhotoPaths,
                                        );
                                        if (ctx.mounted) {
                                          Navigator.of(ctx).pop(true);
                                        }
                                        await _updateAssignmentStatus(
                                          assignment,
                                          'IN_PROGRESS',
                                          odometerKm: odoVal,
                                          fuelLevelPct: fuelPct.round(),
                                          notes: notesCtrl.text.trim(),
                                          documentChecklist: {
                                            ...docChecklist,
                                            ...vehicleChecklist,
                                          },
                                          photoUrls: urls,
                                          readyConfirmed: true,
                                          preflightDurationSec: durationSec,
                                          preflightDeclaration: true,
                                          acknowledgedOpenIssueIds: ackIds,
                                          preflightDamagePins: newPins,
                                        );
                                      } on ApiException catch (e) {
                                        setSheetState(() {
                                          submitting = false;
                                          sheetErr = e.message;
                                        });
                                      } catch (e) {
                                        setSheetState(() {
                                          submitting = false;
                                          sheetErr =
                                              'Gagal mengunggah foto kondisi awal: $e';
                                        });
                                      }
                                    },
                              icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              label: Text(
                                submitting
                                    ? 'Mengunggah Foto...'
                                    : 'Mulai Tugas',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    elapsedTimer?.cancel();
    odoCtrl.dispose();
    notesCtrl.dispose();
    if (submitted == true) {
      // handled inside submit callback
    }
  }

  Future<void> _openCompleteAssignmentSheet(
    DriverAssignmentModel assignment,
  ) async {
    final draftKey = 'POST_ASG_${assignment.id}';
    final odoCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    final sidePhotos = <String, String>{};
    final draftPhotoPaths = <String, String>{};
    final newPins = <DamagePinModel>[];
    PreflightContextModel preflightCtx = PreflightContextModel.empty;
    bool contextRequested = false;
    bool draftRestored = false;
    String clearanceStatus = 'GO';
    double fuelPct = 60;
    bool readyConfirmed = false;
    bool submitting = false;
    String? sheetErr;

    final savedDraft = await OfflineDb.instance.loadFormDraft(draftKey);
    if (savedDraft != null) {
      draftRestored = true;
      odoCtrl.text = (savedDraft['odometer'] ?? '').toString();
      notesCtrl.text = (savedDraft['notes'] ?? '').toString();
      final f = savedDraft['fuel_pct'];
      if (f is num) fuelPct = f.toDouble().clamp(0, 100);
      final cs = (savedDraft['clearance_status'] ?? 'GO').toString();
      if (cs == 'GO' || cs == 'GO_WITH_DEFECT' || cs == 'NO_GO') {
        clearanceStatus = cs;
      }
      final rp = savedDraft['damage_pins'];
      if (rp is List) {
        for (final item in rp.whereType<Map>()) {
          newPins.add(
            DamagePinModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      final rawPaths = savedDraft['photo_paths'];
      if (rawPaths is Map) {
        for (final e in rawPaths.entries) {
          final path = e.value?.toString() ?? '';
          final dataUrl = await OfflineDb.readLocalFileAsDataUrl(path);
          if (dataUrl != null) {
            sidePhotos[e.key.toString()] = dataUrl;
            draftPhotoPaths[e.key.toString()] = path;
          }
        }
      }
    }

    if (!mounted) {
      odoCtrl.dispose();
      notesCtrl.dispose();
      return;
    }

    void persistDraft() {
      unawaited(
        _saveWizardDraft(
          draftKey: draftKey,
          taskKind: 'DRIVER_ASSIGNMENT',
          taskId: assignment.id,
          phase: 'POST_FLIGHT',
          fields: {
            'odometer': odoCtrl.text.trim(),
            'notes': notesCtrl.text,
            'fuel_pct': fuelPct.round(),
            'clearance_status': clearanceStatus,
            'damage_pins': newPins.map((p) => p.toJson()).toList(),
          },
          photoPaths: draftPhotoPaths,
        ),
      );
    }

    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!contextRequested) {
            contextRequested = true;
            ref
                .read(poolStationApiProvider)
                .getPreflightContext(kind: 'assignment', taskId: assignment.id)
                .then((loadedCtx) {
              if (ctx.mounted) {
                setSheetState(() => preflightCtx = loadedCtx);
              }
            }).catchError((_) {});
          }

          final odoVal = int.tryParse(odoCtrl.text.trim()) ?? 0;
          final requiredKeys = const [
            'FRONT',
            'LEFT',
            'BACK',
            'RIGHT',
            'ODOMETER_FUEL',
          ];
          final photosReady =
              requiredKeys.every((k) => (sidePhotos[k] ?? '').isNotEmpty);
          final notesReady = notesCtrl.text.trim().length >= 3;
          final allReady = odoVal > 0 && photosReady && notesReady;
          if (!allReady && readyConfirmed) {
            readyConfirmed = false;
          }

          final missing = <String>[];
          if (odoVal <= 0) missing.add('Odometer akhir (> 0 km)');
          if (!photosReady) {
            missing.add('Foto akhir (${sidePhotos.length}/5)');
          }
          if (!notesReady) {
            missing.add('Catatan kondisi akhir / kejadian di jalan (min. 3 karakter)');
          }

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
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Inspeksi Akhir — Tutup ${assignment.assignmentCode}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${assignment.requesterName} · ${assignment.vehicleNote} — foto kondisi akhir untuk dibandingkan dengan foto awal.',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    if (draftRestored) _buildDraftRestoredBanner(),
                    TextField(
                      controller: odoCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) {
                        setSheetState(() {});
                        persistDraft();
                      },
                      decoration: const InputDecoration(
                        labelText: 'Odometer Akhir (km) *',
                        hintText: 'Contoh: 45320',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Indikator BBM Bar Akhir',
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
                            fontWeight: FontWeight.w800,
                            color: AppTokens.primary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    _FuelBarIndicator(fuelPct: fuelPct),
                    Slider(
                      value: fuelPct,
                      min: 0,
                      max: 100,
                      divisions: 20,
                      activeColor: AppTokens.primary,
                      onChanged: submitting
                          ? null
                          : (v) {
                              setSheetState(() => fuelPct = v);
                              persistDraft();
                            },
                    ),
                    const SizedBox(height: AppTokens.s2),
                    _FourSidePhotoGrid(
                      title: 'Foto Akhir Wajib 4 Sisi + Odo & BBM Bar (${sidePhotos.length}/5)',
                      includeOdometerSlot: true,
                      photos: sidePhotos,
                      disabled: submitting,
                      onCapture: (slot) async {
                        try {
                          final dataUrl = await _captureGuidedWatermarkedPhoto(
                            slotKey: slot,
                            plateNumber: assignment.vehicleNote,
                          );
                          if (dataUrl != null) {
                            final savedPath = await _persistDraftSlotPhoto(
                              draftKey,
                              slot,
                              dataUrl,
                            );
                            setSheetState(() {
                              sidePhotos[slot] = dataUrl;
                              if (savedPath != null) {
                                draftPhotoPaths[slot] = savedPath;
                              }
                              sheetErr = null;
                            });
                            persistDraft();
                          }
                        } catch (e) {
                          setSheetState(
                            () => sheetErr = 'Kamera gagal: $e',
                          );
                        }
                      },
                      onRemove: (slot) {
                        final oldPath = draftPhotoPaths.remove(slot);
                        if (oldPath != null) {
                          unawaited(OfflineDb.deleteLocalMediaFile(oldPath));
                        }
                        setSheetState(() => sidePhotos.remove(slot));
                        persistDraft();
                      },
                    ),
                    const SizedBox(height: AppTokens.s3),
                    CarDamagePinPad(
                      existingPins: preflightCtx.existingDamagePins,
                      newPins: newPins,
                      disabled: submitting,
                      onAddPin: (pin) {
                        setSheetState(() => newPins.add(pin));
                        persistDraft();
                      },
                      onRemovePin: (pinId) {
                        setSheetState(
                          () => newPins.removeWhere((p) => p.id == pinId),
                        );
                        persistDraft();
                      },
                    ),
                    const SizedBox(height: AppTokens.s3),
                    PostflightMelSelector(
                      selectedStatus: clearanceStatus,
                      disabled: submitting,
                      notesController: notesCtrl,
                      onStatusChanged: (st) {
                        setSheetState(() => clearanceStatus = st);
                        persistDraft();
                      },
                      onNotesChanged: () {
                        setSheetState(() {});
                        persistDraft();
                      },
                    ),
                    const SizedBox(height: AppTokens.s3),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 3,
                      onChanged: (_) {
                        setSheetState(() {});
                        persistDraft();
                      },
                      decoration: const InputDecoration(
                        labelText: 'Catatan Akhir / Kejadian di Jalan (Wajib) *',
                        hintText:
                            'Contoh: Bodi aman, tidak ada kejadian di jalan (atau tulis detail baret/kendala)',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    Container(
                      padding: const EdgeInsets.all(AppTokens.s3),
                      decoration: BoxDecoration(
                        color: allReady
                            ? AppTokens.availableSoft
                            : AppTokens.dueSoonSoft,
                        borderRadius: BorderRadius.circular(AppTokens.rMd),
                        border: Border.all(
                          color: allReady
                              ? AppTokens.available
                              : AppTokens.dueSoon.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!allReady)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                'Lengkapi dulu:\n${missing.map((m) => '• $m').join('\n')}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTokens.textPrimary,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            activeColor: AppTokens.available,
                            value: readyConfirmed,
                            onChanged: (allReady && !submitting)
                                ? (v) => setSheetState(
                                      () => readyConfirmed = v ?? false,
                                    )
                                : null,
                            title: const Text(
                              'Saya pastikan 5 foto kondisi akhir, odometer, BBM bar & catatan kejadian di jalan sudah lengkap untuk menutup tugas.',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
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
                      style: FilledButton.styleFrom(
                        backgroundColor: clearanceStatus == 'NO_GO'
                            ? AppTokens.overdue
                            : clearanceStatus == 'GO_WITH_DEFECT'
                                ? AppTokens.maintenance
                                : AppTokens.available,
                        foregroundColor: AppTokens.surface,
                      ),
                      onPressed: (submitting || !allReady || !readyConfirmed)
                          ? null
                          : () async {
                              setSheetState(() {
                                submitting = true;
                                sheetErr = null;
                              });
                              try {
                                final urls =
                                    await _uploadAssignmentInspectionPhotos(
                                  assignment: assignment,
                                  sidePhotos: sidePhotos,
                                  phase: 'END',
                                );
                                await _clearWizardDraft(
                                  draftKey,
                                  draftPhotoPaths,
                                );
                                if (ctx.mounted) Navigator.of(ctx).pop(true);
                                await _updateAssignmentStatus(
                                  assignment,
                                  'COMPLETED',
                                  odometerKm: odoVal,
                                  fuelLevelPct: fuelPct.round(),
                                  notes: notesCtrl.text.trim(),
                                  photoUrls: urls,
                                  readyConfirmed: true,
                                  driverClearanceStatus: clearanceStatus,
                                  postflightDamagePins: newPins,
                                );
                              } on ApiException catch (e) {
                                setSheetState(() {
                                  submitting = false;
                                  sheetErr = e.message;
                                });
                              } catch (e) {
                                setSheetState(() {
                                  submitting = false;
                                  sheetErr =
                                      'Gagal mengunggah foto kondisi akhir: $e';
                                });
                              }
                            },
                      icon: const Icon(Icons.check_circle_rounded, size: 18),
                      label: Text(
                        submitting
                            ? 'Mengunggah Foto...'
                            : 'Selesaikan & Tutup Tugas',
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
    odoCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _acknowledgeTask(
    String kind,
    String taskId,
    String label,
  ) async {
    setState(() => _ackingTaskId = taskId);
    try {
      await ref.read(poolStationApiProvider).acknowledgeDriverTask(
            kind: kind,
            taskId: taskId,
          );
      await HapticFeedback.mediumImpact();
      await ref.read(driverNotificationProvider.notifier).refreshNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.available,
          content: Text(
            'Penugasan $label dikonfirmasi — status Terjadwalkan & terkunci di jadwal Anda.',
          ),
        ),
      );
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppTokens.overdue, content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _ackingTaskId = null);
    }
  }

  Future<void> _openExpenseSheet(SopWorkflowModel wf) async {
    String expenseType = 'FUEL';
    final amountCtrl = TextEditingController();
    final litersCtrl = TextEditingController();
    final merchantCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String uploadedReceiptUrl = '';
    Uint8List? receiptPreviewBytes;
    bool uploadingReceipt = false;
    bool submitting = false;
    String? sheetErr;
    final api = ref.read(poolStationApiProvider);

    Future<void> pickReceipt(
      ImageSource source,
      void Function(void Function()) setSheetState,
    ) async {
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
          receiptPreviewBytes = bytes;
          uploadingReceipt = true;
          sheetErr = null;
        });
        final serverUrl = await api.uploadExpenseReceipt(
          bytes: bytes,
          filename: shot.name.isNotEmpty ? shot.name : 'nota.jpg',
          bookingId: wf.bookingId,
          tripCode: wf.bookingCode,
          expenseCategory: expenseType,
        );
        setSheetState(() {
          uploadedReceiptUrl = serverUrl;
          uploadingReceipt = false;
        });
      } on ApiException catch (e) {
        setSheetState(() {
          uploadingReceipt = false;
          sheetErr = e.message;
        });
      } catch (e) {
        setSheetState(() {
          uploadingReceipt = false;
          sheetErr = 'Gagal unggah foto bon: $e';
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
                      'Catat BBM / Biaya Perjalanan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    Text(
                      '${wf.plateNumber} · ${wf.bookingCode} (bon terikat pada kode perjalanan)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final opt in _kExpenseTypes)
                          ChoiceChip(
                            label: Text(opt.$2),
                            selected: expenseType == opt.$1,
                            selectedColor: AppTokens.primarySoft,
                            onSelected: submitting
                                ? null
                                : (_) =>
                                    setSheetState(() => expenseType = opt.$1),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s3),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Nominal Biaya (Rp) *',
                        hintText: 'Contoh: 150000',
                      ),
                    ),
                    if (expenseType == 'FUEL') ...[
                      const SizedBox(height: AppTokens.s2),
                      TextField(
                        controller: litersCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Jumlah Liter BBM (Opsional)',
                          hintText: 'Contoh: 15.5',
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTokens.s2),
                    TextField(
                      controller: merchantCtrl,
                      decoration: const InputDecoration(
                        labelText: 'SPBU / Gerbang Tol / Merchant (Opsional)',
                        hintText: 'Contoh: SPBU Pertamina 34-40122',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan (Opsional)',
                        hintText: 'Contoh: Top-up saldo E-Toll / isi Pertamax',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    Container(
                      padding: const EdgeInsets.all(AppTokens.s3),
                      decoration: BoxDecoration(
                        color: AppTokens.subtle,
                        borderRadius: BorderRadius.circular(AppTokens.rMd),
                        border: Border.all(
                          color: uploadedReceiptUrl.isNotEmpty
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
                                uploadedReceiptUrl.isNotEmpty
                                    ? Icons.check_circle_rounded
                                    : Icons.receipt_long_outlined,
                                size: 17,
                                color: uploadedReceiptUrl.isNotEmpty
                                    ? AppTokens.available
                                    : AppTokens.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  uploadingReceipt
                                      ? 'Mengunggah bon ke storage...'
                                      : uploadedReceiptUrl.isNotEmpty
                                          ? 'Foto bon terikat ke ${wf.bookingCode}'
                                          : 'Lampirkan Foto Bon / Struk (Disarankan)',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: AppTokens.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (receiptPreviewBytes != null) ...[
                            const SizedBox(height: AppTokens.s2),
                            ClipRRect(
                              borderRadius:
                                  BorderRadius.circular(AppTokens.rSm),
                              child: Image.memory(
                                receiptPreviewBytes!,
                                height: 120,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppTokens.s2),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: uploadingReceipt || submitting
                                      ? null
                                      : () => pickReceipt(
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
                                  onPressed: uploadingReceipt || submitting
                                      ? null
                                      : () => pickReceipt(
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
                      onPressed: uploadingReceipt || submitting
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
                              final liters =
                                  double.tryParse(litersCtrl.text.trim());
                              setSheetState(() {
                                submitting = true;
                                sheetErr = null;
                              });
                              try {
                                if (uploadedReceiptUrl.isNotEmpty) {
                                  await api.createDriverExpense(
                                    taskKind: 'POOL_BOOKING',
                                    bookingId: wf.bookingId,
                                    expenseCategory: expenseType,
                                    amount: amount,
                                    liters:
                                        expenseType == 'FUEL' ? liters : null,
                                    merchantName: merchantCtrl.text.trim(),
                                    description: descCtrl.text.trim(),
                                    receiptImageUrl: uploadedReceiptUrl,
                                  );
                                } else {
                                  await api.createTripExpense(
                                    bookingId: wf.bookingId,
                                    expenseType: expenseType,
                                    amount: amount,
                                    liters:
                                        expenseType == 'FUEL' ? liters : null,
                                  );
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
                                  sheetErr = 'Gagal menyimpan biaya: $e';
                                });
                              }
                            },
                      icon: const Icon(Icons.receipt_long_rounded, size: 18),
                      label: Text(
                        submitting ? 'Menyimpan...' : 'Simpan Biaya',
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
        const SnackBar(
          backgroundColor: AppTokens.available,
          content: Text('Biaya perjalanan tercatat untuk Admin GA.'),
        ),
      );
    }
  }

  Future<void> _openPreCheckoutSheet(SopWorkflowModel wf) async {
    final draftKey = 'PRE_POOL_${wf.bookingId}';
    final openedAt = DateTime.now();
    final odoCtrl = TextEditingController(text: '${wf.lastOdometerKm}');
    final etollCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    double fuelPct = 85;
    final documentChecklist = <String, bool>{
      'DOC_STNK': false,
      'DOC_SIM': false,
      'DOC_KEYS_CARDS': false,
      'DOC_SURAT_JALAN': false,
    };
    const docLabels = <(String, String)>[
      ('DOC_STNK', 'STNK asli & pajak kendaraan masih aktif'),
      ('DOC_SIM', 'SIM pengemudi asli & masih berlaku'),
      ('DOC_KEYS_CARDS', 'Kunci kendaraan, kartu E-Toll / BBM siap'),
      ('DOC_SURAT_JALAN', 'Surat Jalan / dokumen tugas sudah dicek'),
    ];
    const defaultVehicleChecks = <(String, String)>[
      ('VEH_TIRES', 'Ban & tekanan angin dalam kondisi baik'),
      ('VEH_BRAKES', 'Rem & kemudi berfungsi normal'),
      ('VEH_LIGHTS', 'Lampu utama, rem & sein menyala baik'),
      ('VEH_WIPERS', 'Wiper, spion & klakson berfungsi normal'),
      ('VEH_EMERGENCY_KIT', 'AC, ban serep & dongkrak tersedia'),
    ];
    final vehicleItems = wf.checklistItems.isNotEmpty
        ? wf.checklistItems
        : [
            for (final v in defaultVehicleChecks)
              SopChecklistItemModel(
                code: v.$1,
                label: v.$2,
                isRequired: true,
              ),
          ];
    final checklist = <String, bool>{};
    for (final ci in vehicleItems) {
      checklist[ci.code] = false;
    }
    final sidePhotos = <String, String>{};
    final draftPhotoPaths = <String, String>{};
    final newPins = <DamagePinModel>[];
    final verifiedIssueIds = <String>{};
    PreflightContextModel preflightCtx = PreflightContextModel.empty;
    bool openDefectsAcked = false;
    String? verifyingIssueId;
    bool contextRequested = false;
    bool draftRestored = false;
    int step = 0; // 0 = Dokumen & Kelengkapan Unit, 1 = Odo, BBM Bar, 5 Foto & Catatan
    bool readyConfirmed = false;
    bool submitting = false;
    String? sheetErr;
    Timer? elapsedTimer;

    // Pulihkan draft lokal SQLite sebelum membuka sheet (tahan HP mati baterai)
    final savedDraft = await OfflineDb.instance.loadFormDraft(draftKey);
    if (savedDraft != null) {
      draftRestored = true;
      final od = (savedDraft['odometer'] ?? '').toString();
      if (od.isNotEmpty) odoCtrl.text = od;
      final et = (savedDraft['etoll'] ?? '').toString();
      if (et.isNotEmpty) etollCtrl.text = et;
      notesCtrl.text = (savedDraft['notes'] ?? '').toString();
      final f = savedDraft['fuel_pct'];
      if (f is num) fuelPct = f.toDouble().clamp(0, 100);
      final dc = savedDraft['doc_checklist'];
      if (dc is Map) {
        for (final k in documentChecklist.keys) {
          if (dc[k] is bool) documentChecklist[k] = dc[k] as bool;
        }
      }
      final vc = savedDraft['veh_checklist'];
      if (vc is Map) {
        for (final k in checklist.keys) {
          if (vc[k] is bool) checklist[k] = vc[k] as bool;
        }
      }
      final rp = savedDraft['damage_pins'];
      if (rp is List) {
        for (final item in rp.whereType<Map>()) {
          newPins.add(
            DamagePinModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      final rawPaths = savedDraft['photo_paths'];
      if (rawPaths is Map) {
        for (final e in rawPaths.entries) {
          final path = e.value?.toString() ?? '';
          final dataUrl = await OfflineDb.readLocalFileAsDataUrl(path);
          if (dataUrl != null) {
            sidePhotos[e.key.toString()] = dataUrl;
            draftPhotoPaths[e.key.toString()] = path;
          }
        }
      }
    }

    if (!mounted) {
      odoCtrl.dispose();
      etollCtrl.dispose();
      notesCtrl.dispose();
      return;
    }

    void persistDraft() {
      unawaited(
        _saveWizardDraft(
          draftKey: draftKey,
          taskKind: 'POOL_BOOKING',
          taskId: wf.bookingId,
          phase: 'PRE_FLIGHT',
          fields: {
            'odometer': odoCtrl.text.trim(),
            'etoll': etollCtrl.text.trim(),
            'notes': notesCtrl.text,
            'fuel_pct': fuelPct.round(),
            'doc_checklist': documentChecklist,
            'veh_checklist': checklist,
            'damage_pins': newPins.map((p) => p.toJson()).toList(),
          },
          photoPaths: draftPhotoPaths,
        ),
      );
    }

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
            if (!contextRequested) {
              contextRequested = true;
              elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
                if (ctx.mounted) setSheetState(() {});
              });
              ref
                  .read(poolStationApiProvider)
                  .getPreflightContext(kind: 'pool', taskId: wf.bookingId)
                  .then((loadedCtx) {
                if (ctx.mounted) {
                  setSheetState(() => preflightCtx = loadedCtx);
                }
              }).catchError((_) {});
            }

            final vehDoneCount =
                checklist.values.where((v) => v).length;
            final vehAllReady = vehDoneCount == vehicleItems.length;
            final docsDoneCount =
                documentChecklist.values.where((v) => v).length;
            final docsAllReady = docsDoneCount == docLabels.length;
            final defectsOk =
                preflightCtx.openDefects.isEmpty || openDefectsAcked;
            final step1Ready =
                (wf.isEmergency || (docsAllReady && vehAllReady)) && defectsOk;
            final requiredPhotoKeys = wf.isEmergency
                ? const <String>[]
                : const <String>[
                    'FRONT',
                    'LEFT',
                    'BACK',
                    'RIGHT',
                    'ODOMETER_FUEL',
                  ];
            final minPhotos = wf.isEmergency ? 1 : 5;
            final photosReady = wf.isEmergency
                ? sidePhotos.isNotEmpty
                : requiredPhotoKeys
                    .every((k) => (sidePhotos[k] ?? '').isNotEmpty);
            final odoVal = int.tryParse(odoCtrl.text.trim()) ?? 0;
            final notesTrimmed = notesCtrl.text.trim();
            final notesReady = wf.isEmergency || notesTrimmed.length >= 3;
            final allPrereqsMet = (wf.isEmergency || docsAllReady) &&
                defectsOk &&
                odoVal > 0 &&
                photosReady &&
                notesReady;
            if (!allPrereqsMet && readyConfirmed) {
              readyConfirmed = false;
            }

            final missingItems = <String>[];
            if (!defectsOk) {
              missingItems.add('Konfirmasi temuan terbuka pada unit');
            }
            if (!wf.isEmergency && !docsAllReady) {
              missingItems.add(
                'Dokumen siap ($docsDoneCount/${docLabels.length})',
              );
            }
            if (odoVal <= 0) missingItems.add('Odometer awal (> 0 km)');
            if (!photosReady) {
              missingItems.add(
                wf.isEmergency
                    ? 'Min. 1 foto kondisi'
                    : 'Foto kondisi (${sidePhotos.length}/5)',
              );
            }
            if (!notesReady) {
              missingItems.add('Catatan kondisi (min. 3 karakter)');
            }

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
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Expanded(
                            child: Text(
                              'Kesiapan Sebelum Memulai Perjalanan',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          _buildPreflightTimerPill(openedAt),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        step == 0
                            ? 'Langkah 1/2 · Preflight (Dokumen & Unit) — ${wf.plateNumber} (${wf.bookingCode})'
                            : 'Langkah 2/2 · Foto 4 Sisi, Odo & BBM — ${wf.plateNumber} (${wf.bookingCode})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppTokens.s2),
                      if (draftRestored) _buildDraftRestoredBanner(),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: AppTokens.primary,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: step == 1
                                    ? AppTokens.primary
                                    : AppTokens.border,
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.s3),

                      if (step == 0) ...[
                        if (preflightCtx.openDefects.isNotEmpty) ...[
                          PreflightOpenDefectsBanner(
                            openDefects: preflightCtx.openDefects,
                            acknowledged: openDefectsAcked,
                            disabled: submitting,
                            onToggleAcknowledge: (v) =>
                                setSheetState(() => openDefectsAcked = v),
                          ),
                          const SizedBox(height: AppTokens.s2),
                        ],
                        if (preflightCtx
                            .pendingRepairVerifications.isNotEmpty) ...[
                          PendingRepairVerificationCard(
                            verifications:
                                preflightCtx.pendingRepairVerifications,
                            verifiedIds: verifiedIssueIds,
                            verifyingId: verifyingIssueId,
                            onVerify: (issueId) async {
                              setSheetState(() => verifyingIssueId = issueId);
                              try {
                                await ref
                                    .read(poolStationApiProvider)
                                    .driverVerifyIssue(issueId: issueId);
                                if (ctx.mounted) {
                                  setSheetState(() {
                                    verifiedIssueIds.add(issueId);
                                    verifyingIssueId = null;
                                  });
                                }
                              } catch (e) {
                                if (ctx.mounted) {
                                  setSheetState(() {
                                    verifyingIssueId = null;
                                    sheetErr = 'Gagal verifikasi perbaikan: $e';
                                  });
                                }
                              }
                            },
                          ),
                          const SizedBox(height: AppTokens.s2),
                        ],
                        // TAHAP 1: Checklist Kesiapan Dokumen
                        Container(
                          padding: const EdgeInsets.all(AppTokens.s3),
                          decoration: BoxDecoration(
                            color: docsAllReady
                                ? AppTokens.availableSoft
                                : AppTokens.subtle,
                            borderRadius: BorderRadius.circular(AppTokens.rMd),
                            border: Border.all(
                              color: docsAllReady
                                  ? AppTokens.available
                                  : AppTokens.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'A. Checklist Kesiapan Dokumen',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: docsAllReady
                                            ? AppTokens.available
                                            : AppTokens.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$docsDoneCount/${docLabels.length}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: docsAllReady
                                          ? AppTokens.available
                                          : AppTokens.primary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              for (final d in docLabels)
                                CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  activeColor: AppTokens.primary,
                                  title: Text(
                                    d.$2,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  value: documentChecklist[d.$1] ?? false,
                                  onChanged: submitting
                                      ? null
                                      : (v) {
                                          setSheetState(
                                            () => documentChecklist[d.$1] =
                                                v ?? false,
                                          );
                                          persistDraft();
                                        },
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppTokens.s2),
                        Container(
                          padding: const EdgeInsets.all(AppTokens.s3),
                          decoration: BoxDecoration(
                            color: vehAllReady
                                ? AppTokens.availableSoft
                                : AppTokens.subtle,
                            borderRadius: BorderRadius.circular(AppTokens.rMd),
                            border: Border.all(
                              color: vehAllReady
                                  ? AppTokens.available
                                  : AppTokens.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'B. Checklist Kesiapan Kendaraan',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        color: vehAllReady
                                            ? AppTokens.available
                                            : AppTokens.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '$vehDoneCount/${vehicleItems.length}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: vehAllReady
                                          ? AppTokens.available
                                          : AppTokens.primary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              for (final ci in vehicleItems)
                                CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  activeColor: AppTokens.primary,
                                  title: Text(
                                    '${ci.label}${ci.isRequired ? " *" : ""}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  value: checklist[ci.code] ?? false,
                                  onChanged: submitting
                                      ? null
                                      : (v) {
                                          setSheetState(
                                            () => checklist[ci.code] =
                                                v ?? false,
                                          );
                                          persistDraft();
                                        },
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppTokens.s4),
                        Row(
                          children: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(false),
                              child: const Text('Batal'),
                            ),
                            const Spacer(),
                            FilledButton.icon(
                              onPressed: step1Ready
                                  ? () => setSheetState(() {
                                        step = 1;
                                        sheetErr = null;
                                      })
                                  : null,
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 17,
                              ),
                              label:
                                  const Text('Lanjut: Foto 4 Sisi & Odo/BBM'),
                            ),
                          ],
                        ),
                      ] else ...[
                        // TAHAP 2: Kondisi Kendaraan, Foto 4 Sisi + Plat & Odo/BBM Bar + Catatan
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: odoCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) {
                                  setSheetState(() {});
                                  persistDraft();
                                },
                                decoration: const InputDecoration(
                                  labelText: 'Odometer Awal (km) *',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: TextField(
                                controller: etollCtrl,
                                keyboardType: TextInputType.number,
                                onChanged: (_) => persistDraft(),
                                decoration: const InputDecoration(
                                  labelText: 'Saldo E-Toll (Rp)',
                                  helperText: 'Isi saldo kartu saat ini',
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
                              'Indikator BBM Bar Awal',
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
                                fontWeight: FontWeight.w800,
                                color: AppTokens.primary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        _FuelBarIndicator(fuelPct: fuelPct),
                        Slider(
                          value: fuelPct,
                          min: 0,
                          max: 100,
                          divisions: 20,
                          activeColor: AppTokens.primary,
                          onChanged: (v) {
                            setSheetState(() => fuelPct = v);
                            persistDraft();
                          },
                        ),
                        const SizedBox(height: AppTokens.s2),
                        _FourSidePhotoGrid(
                          title: wf.isEmergency
                              ? 'Foto Kondisi (Break-Glass: min. 1 foto, disarankan 5)'
                              : 'Foto Wajib 4 Sisi + Odo & BBM Bar (${sidePhotos.length}/5)',
                          includeOdometerSlot: true,
                          photos: sidePhotos,
                          disabled: submitting,
                          onCapture: (slot) async {
                            try {
                              final dataUrl =
                                  await _captureGuidedWatermarkedPhoto(
                                slotKey: slot,
                                plateNumber: wf.plateNumber,
                              );
                              if (dataUrl != null) {
                                final savedPath = await _persistDraftSlotPhoto(
                                  draftKey,
                                  slot,
                                  dataUrl,
                                );
                                setSheetState(() {
                                  sidePhotos[slot] = dataUrl;
                                  if (savedPath != null) {
                                    draftPhotoPaths[slot] = savedPath;
                                  }
                                  sheetErr = null;
                                });
                                persistDraft();
                              }
                            } catch (e) {
                              setSheetState(
                                () => sheetErr = 'Kamera gagal: $e',
                              );
                            }
                          },
                          onRemove: (slot) {
                            final oldPath = draftPhotoPaths.remove(slot);
                            if (oldPath != null) {
                              unawaited(OfflineDb.deleteLocalMediaFile(oldPath));
                            }
                            setSheetState(() => sidePhotos.remove(slot));
                            persistDraft();
                          },
                        ),
                        const SizedBox(height: AppTokens.s3),
                        CarDamagePinPad(
                          existingPins: preflightCtx.existingDamagePins,
                          newPins: newPins,
                          disabled: submitting,
                          onAddPin: (pin) {
                            setSheetState(() => newPins.add(pin));
                            persistDraft();
                          },
                          onRemovePin: (pinId) {
                            setSheetState(
                              () => newPins.removeWhere((p) => p.id == pinId),
                            );
                            persistDraft();
                          },
                        ),
                        const SizedBox(height: AppTokens.s3),
                        TextField(
                          controller: notesCtrl,
                          maxLines: 3,
                          onChanged: (_) {
                            setSheetState(() {});
                            persistDraft();
                          },
                          decoration: const InputDecoration(
                            labelText:
                                'Catatan Tambahan Kondisi Kendaraan (Wajib) *',
                            hintText:
                                'Contoh: Bodi mulus, ban normal, AC dingin, tidak ada baret baru, siap jalan',
                          ),
                        ),
                        const SizedBox(height: AppTokens.s3),

                        // Konfirmasi Memulai Perjalanan (Gated)
                        Container(
                          padding: const EdgeInsets.all(AppTokens.s3),
                          decoration: BoxDecoration(
                            color: allPrereqsMet
                                ? AppTokens.availableSoft
                                : AppTokens.dueSoonSoft,
                            borderRadius: BorderRadius.circular(AppTokens.rMd),
                            border: Border.all(
                              color: allPrereqsMet
                                  ? AppTokens.available
                                  : AppTokens.dueSoon.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                allPrereqsMet
                                    ? 'Siap Konfirmasi Memulai Perjalanan'
                                    : 'Terkunci — Lengkapi Dulu:',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: allPrereqsMet
                                      ? AppTokens.available
                                      : AppTokens.maintenance,
                                ),
                              ),
                              if (!allPrereqsMet) ...[
                                const SizedBox(height: 4),
                                Text(
                                  missingItems.map((m) => '• $m').join('\n'),
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTokens.textPrimary,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                              CheckboxListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                activeColor: AppTokens.available,
                                value: readyConfirmed,
                                onChanged: (allPrereqsMet && !submitting)
                                    ? (v) => setSheetState(
                                          () => readyConfirmed = v ?? false,
                                        )
                                    : null,
                                title: const Text(
                                  'Pernyataan Kelayakan Jalan: Saya pastikan dokumen siap, foto 4 sisi + plat nomor + odo/BBM bar terlampir, catatan lengkap, dan kendaraan layak jalan.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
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
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: submitting
                                  ? null
                                  : () => setSheetState(() => step = 0),
                              icon: const Icon(
                                Icons.arrow_back_rounded,
                                size: 16,
                              ),
                              label: const Text('Kembali'),
                            ),
                            const SizedBox(width: AppTokens.s2),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: (submitting ||
                                        !allPrereqsMet ||
                                        !readyConfirmed)
                                    ? null
                                    : () async {
                                        final odo =
                                            int.tryParse(odoCtrl.text.trim()) ??
                                                0;
                                        if (odo <= 0) {
                                          setSheetState(
                                            () => sheetErr =
                                                'Odometer awal wajib diisi.',
                                          );
                                          return;
                                        }
                                        final orderedPhotos = <String>[
                                          for (final k in const [
                                            'FRONT',
                                            'LEFT',
                                            'BACK',
                                            'RIGHT',
                                            'ODOMETER_FUEL',
                                          ])
                                            if ((sidePhotos[k] ?? '').isNotEmpty)
                                              sidePhotos[k]!,
                                        ];
                                        if (orderedPhotos.length < minPhotos) {
                                          setSheetState(
                                            () => sheetErr = wf.isEmergency
                                                ? 'Mode Break-Glass membutuhkan minimal 1 foto kondisi kendaraan.'
                                                : 'Wajib lengkapi 5 foto (Depan+Plat, Samping Kiri, Belakang+Plat, Samping Kanan, serta Odo & BBM Bar).',
                                          );
                                          return;
                                        }
                                        final txId = const Uuid().v4();
                                        final durationSec = DateTime.now()
                                            .difference(openedAt)
                                            .inSeconds
                                            .clamp(1, 86400);
                                        final ackIds = preflightCtx.openDefects
                                            .map((d) => d.id)
                                            .toList();
                                        final etollVal = double.tryParse(
                                              etollCtrl.text.trim(),
                                            ) ??
                                            0;
                                        setSheetState(() {
                                          submitting = true;
                                          sheetErr = null;
                                        });
                                        try {
                                          await ref
                                              .read(
                                                driverGpsTrackerProvider
                                                    .notifier,
                                              )
                                              .ensureLocationReady();
                                          await ref
                                              .read(poolStationApiProvider)
                                              .submitSopPreCheckout(
                                                bookingId: wf.bookingId,
                                                odometerKm: odo,
                                                fuelLevelPct: fuelPct.round(),
                                                etollBalance: etollVal,
                                                checklist: checklist,
                                                documentChecklist:
                                                    documentChecklist,
                                                notes: notesTrimmed,
                                                readyConfirmed: readyConfirmed,
                                                preflightDurationSec:
                                                    durationSec,
                                                preflightDeclaration: true,
                                                acknowledgedOpenIssueIds:
                                                    ackIds,
                                                preflightDamagePins: newPins,
                                                photoUrls: orderedPhotos,
                                                idempotencyKey: txId,
                                              );
                                          await _clearWizardDraft(
                                            draftKey,
                                            draftPhotoPaths,
                                          );
                                          if (ctx.mounted) {
                                            Navigator.of(ctx).pop(true);
                                          }
                                        } on ApiException catch (e) {
                                          if (e.isNetworkError) {
                                            final mediaDrafts =
                                                <OfflineMediaDraft>[];
                                            for (final entry
                                                in sidePhotos.entries) {
                                              final path = await OfflineDb
                                                  .persistDataUrlToAppDocs(
                                                entry.value,
                                                prefix:
                                                    'pre_${entry.key.toLowerCase()}',
                                              );
                                              if (path != null) {
                                                mediaDrafts.add(
                                                  OfflineMediaDraft(
                                                    localFilePath: path,
                                                    category: entry.key ==
                                                            'ODOMETER_FUEL'
                                                        ? 'ODOMETER'
                                                        : 'BODY_${entry.key}',
                                                  ),
                                                );
                                              }
                                            }
                                            await ref
                                                .read(
                                                  offlineSyncProvider.notifier,
                                                )
                                                .enqueueTransaction(
                                                  clientTxId: txId,
                                                  bookingId: wf.bookingId,
                                                  actionType: 'PRE_CHECKOUT',
                                                  endpoint:
                                                      '/sop/bookings/${wf.bookingId}/pre-checkout',
                                                  payload: <String, dynamic>{
                                                    'odometer_km': odo,
                                                    'fuel_level_pct':
                                                        fuelPct.round(),
                                                    'etoll_balance': etollVal,
                                                    'checklist': checklist,
                                                    'document_checklist':
                                                        documentChecklist,
                                                    'notes': notesTrimmed,
                                                    'ready_confirmed':
                                                        readyConfirmed,
                                                    'preflight_duration_sec':
                                                        durationSec,
                                                    'preflight_declaration':
                                                        true,
                                                    if (ackIds.isNotEmpty)
                                                      'acknowledged_open_issue_ids':
                                                          ackIds,
                                                    'preflight_damage_pins':
                                                        newPins
                                                            .map((p) =>
                                                                p.toJson())
                                                            .toList(),
                                                    'photo_urls':
                                                        const <String>[],
                                                    'channel': 'DRIVER_APP',
                                                  },
                                                  media: mediaDrafts,
                                                );
                                            await _clearWizardDraft(
                                              draftKey,
                                              draftPhotoPaths,
                                            );
                                            if (ctx.mounted) {
                                              Navigator.of(ctx).pop(false);
                                            }
                                            if (mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  backgroundColor:
                                                      AppTokens.maintenance,
                                                  content: Text(
                                                    'Tersimpan Offline — akan disinkronkan otomatis saat sinyal kembali.',
                                                  ),
                                                ),
                                              );
                                            }
                                            return;
                                          }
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
                                icon: const Icon(
                                  Icons.qr_code_2_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  submitting
                                      ? 'Menyimpan...'
                                      : 'Mulai & Terbitkan QR',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    elapsedTimer?.cancel();
    odoCtrl.dispose();
    etollCtrl.dispose();
    notesCtrl.dispose();

    if (saved == true && mounted) {
      await _load();
      if (!mounted) return;
      final refreshed =
          _workflows.where((w) => w.bookingId == wf.bookingId).firstOrNull;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTokens.available,
          content: Text(
            'Ceklist kesiapan selesai! Tunjukkan QR Gate Pass ke Pos Security untuk berangkat.',
          ),
        ),
      );
      if (refreshed != null && refreshed.qrImageBytes != null) {
        _showLargeQrDialog(refreshed);
      }
    }
  }

  Future<void> _openPostCheckinSheet(SopWorkflowModel wf) async {
    final draftKey = 'POST_POOL_${wf.bookingId}';
    final startOdo = wf.preCheckoutOdometerKm ?? wf.lastOdometerKm;
    final initialEtoll = wf.preCheckoutEtollBalance != null
        ? wf.preCheckoutEtollBalance!.round().toString()
        : '0';
    final odoCtrl = TextEditingController(text: '$startOdo');
    final etollCtrl = TextEditingController(text: initialEtoll);
    final notesCtrl = TextEditingController();
    final issueTitleCtrl = TextEditingController();
    double fuelPct = (wf.preCheckoutFuelPct ?? 70).toDouble().clamp(0, 100);
    final sidePhotos = <String, String>{};
    final draftPhotoPaths = <String, String>{};
    final newPins = <DamagePinModel>[];
    PreflightContextModel preflightCtx = PreflightContextModel.empty;
    bool contextRequested = false;
    bool draftRestored = false;
    String clearanceStatus = 'GO';
    bool reportIssue = false;
    String issueCategory = 'BODY';
    String issuePriority = 'MEDIUM';
    bool isUnsafeToDrive = false;
    bool postReadyConfirmed = false;
    bool submitting = false;
    String? sheetErr;

    final savedDraft = await OfflineDb.instance.loadFormDraft(draftKey);
    if (savedDraft != null) {
      draftRestored = true;
      final od = (savedDraft['odometer'] ?? '').toString();
      if (od.isNotEmpty) odoCtrl.text = od;
      final et = (savedDraft['etoll'] ?? '').toString();
      if (et.isNotEmpty) etollCtrl.text = et;
      notesCtrl.text = (savedDraft['notes'] ?? '').toString();
      final f = savedDraft['fuel_pct'];
      if (f is num) fuelPct = f.toDouble().clamp(0, 100);
      final cs = (savedDraft['clearance_status'] ?? 'GO').toString();
      if (cs == 'GO' || cs == 'GO_WITH_DEFECT' || cs == 'NO_GO') {
        clearanceStatus = cs;
      }
      final rp = savedDraft['damage_pins'];
      if (rp is List) {
        for (final item in rp.whereType<Map>()) {
          newPins.add(
            DamagePinModel.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
      final rawPaths = savedDraft['photo_paths'];
      if (rawPaths is Map) {
        for (final e in rawPaths.entries) {
          final path = e.value?.toString() ?? '';
          final dataUrl = await OfflineDb.readLocalFileAsDataUrl(path);
          if (dataUrl != null) {
            sidePhotos[e.key.toString()] = dataUrl;
            draftPhotoPaths[e.key.toString()] = path;
          }
        }
      }
    }

    if (!mounted) {
      odoCtrl.dispose();
      etollCtrl.dispose();
      notesCtrl.dispose();
      issueTitleCtrl.dispose();
      return;
    }

    void persistDraft() {
      unawaited(
        _saveWizardDraft(
          draftKey: draftKey,
          taskKind: 'POOL_BOOKING',
          taskId: wf.bookingId,
          phase: 'POST_FLIGHT',
          fields: {
            'odometer': odoCtrl.text.trim(),
            'etoll': etollCtrl.text.trim(),
            'notes': notesCtrl.text,
            'fuel_pct': fuelPct.round(),
            'clearance_status': clearanceStatus,
            'damage_pins': newPins.map((p) => p.toJson()).toList(),
          },
          photoPaths: draftPhotoPaths,
        ),
      );
    }

    final resultMsg = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            if (!contextRequested) {
              contextRequested = true;
              ref
                  .read(poolStationApiProvider)
                  .getPreflightContext(kind: 'pool', taskId: wf.bookingId)
                  .then((loadedCtx) {
                if (ctx.mounted) {
                  setSheetState(() => preflightCtx = loadedCtx);
                }
              }).catchError((_) {});
            }

            final requiredKeys = const [
              'FRONT',
              'LEFT',
              'BACK',
              'RIGHT',
              'ODOMETER_FUEL',
            ];
            final postPhotosReady = wf.isEmergency
                ? sidePhotos.isNotEmpty
                : requiredKeys.every((k) => (sidePhotos[k] ?? '').isNotEmpty);
            final postNotesReady = notesCtrl.text.trim().length >= 3;
            final postOdoVal = int.tryParse(odoCtrl.text.trim()) ?? 0;
            final postAllReady =
                postOdoVal >= startOdo && postPhotosReady && postNotesReady;
            if (!postAllReady && postReadyConfirmed) {
              postReadyConfirmed = false;
            }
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
                      if (draftRestored) _buildDraftRestoredBanner(),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: odoCtrl,
                              keyboardType: TextInputType.number,
                              onChanged: (_) {
                                setSheetState(() {});
                                persistDraft();
                              },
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
                              onChanged: (_) => persistDraft(),
                              decoration: const InputDecoration(
                                labelText: 'Saldo Akhir E-Toll (Rp)',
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
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      _FuelBarIndicator(fuelPct: fuelPct),
                      Slider(
                        value: fuelPct,
                        min: 0,
                        max: 100,
                        divisions: 20,
                        activeColor: AppTokens.primary,
                        onChanged: (v) {
                          setSheetState(() => fuelPct = v);
                          persistDraft();
                        },
                      ),
                      _FourSidePhotoGrid(
                        title: wf.isEmergency
                            ? 'Foto Akhir Kondisi (min. 1 foto, disarankan 5)'
                            : 'Foto Akhir Wajib 4 Sisi + Odo & BBM Bar (${sidePhotos.length}/5)',
                        includeOdometerSlot: true,
                        photos: sidePhotos,
                        disabled: submitting,
                        onCapture: (slot) async {
                          try {
                            final dataUrl =
                                await _captureGuidedWatermarkedPhoto(
                              slotKey: slot,
                              plateNumber: wf.plateNumber,
                            );
                            if (dataUrl != null) {
                              final savedPath = await _persistDraftSlotPhoto(
                                draftKey,
                                slot,
                                dataUrl,
                              );
                              setSheetState(() {
                                sidePhotos[slot] = dataUrl;
                                if (savedPath != null) {
                                  draftPhotoPaths[slot] = savedPath;
                                }
                                sheetErr = null;
                              });
                              persistDraft();
                            }
                          } catch (e) {
                            setSheetState(
                              () => sheetErr = 'Kamera gagal: $e',
                            );
                          }
                        },
                        onRemove: (slot) {
                          final oldPath = draftPhotoPaths.remove(slot);
                          if (oldPath != null) {
                            unawaited(OfflineDb.deleteLocalMediaFile(oldPath));
                          }
                          setSheetState(() => sidePhotos.remove(slot));
                          persistDraft();
                        },
                      ),
                      const SizedBox(height: AppTokens.s3),
                      CarDamagePinPad(
                        existingPins: preflightCtx.existingDamagePins,
                        newPins: newPins,
                        disabled: submitting,
                        onAddPin: (pin) {
                          setSheetState(() => newPins.add(pin));
                          persistDraft();
                        },
                        onRemovePin: (pinId) {
                          setSheetState(
                            () => newPins.removeWhere((p) => p.id == pinId),
                          );
                          persistDraft();
                        },
                      ),
                      const SizedBox(height: AppTokens.s3),
                      PostflightMelSelector(
                        selectedStatus: clearanceStatus,
                        disabled: submitting,
                        notesController: notesCtrl,
                        onStatusChanged: (st) {
                          setSheetState(() {
                            clearanceStatus = st;
                            if (st == 'NO_GO') isUnsafeToDrive = true;
                          });
                          persistDraft();
                        },
                        onNotesChanged: () {
                          setSheetState(() {});
                          persistDraft();
                        },
                      ),
                      const SizedBox(height: AppTokens.s2),
                      TextField(
                        controller: notesCtrl,
                        maxLines: 2,
                        onChanged: (_) {
                          setSheetState(() {});
                          persistDraft();
                        },
                        decoration: const InputDecoration(
                          labelText:
                              'Catatan Kondisi Akhir / Kejadian di Jalan (Wajib) *',
                          hintText:
                              'Contoh: Bodi aman, tidak ada kejadian di jalan',
                        ),
                      ),
                      const SizedBox(height: AppTokens.s3),
                      // Opsi Lapor Issue / Kerusakan Unit (SOP Poin 6)
                      Container(
                        padding: const EdgeInsets.all(AppTokens.s3),
                        decoration: BoxDecoration(
                          color: reportIssue
                              ? AppTokens.maintenanceSoft
                              : AppTokens.subtle,
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                          border: Border.all(
                            color: reportIssue
                                ? AppTokens.maintenance
                                : AppTokens.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SwitchListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              activeThumbColor: AppTokens.maintenance,
                              title: const Text(
                                'Laporkan Kerusakan / Issue Unit',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                              subtitle: const Text(
                                'Masuk otomatis ke antrean Issue Triage bengkel/GA',
                                style: TextStyle(fontSize: 11),
                              ),
                              value: reportIssue,
                              onChanged: submitting
                                  ? null
                                  : (v) =>
                                      setSheetState(() => reportIssue = v),
                            ),
                            if (reportIssue) ...[
                              const SizedBox(height: AppTokens.s2),
                              TextField(
                                controller: issueTitleCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Judul Kerusakan / Keluhan *',
                                  hintText:
                                      'Contoh: Lampu rem belakang kiri mati',
                                ),
                              ),
                              const SizedBox(height: AppTokens.s2),
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: issueCategory,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Kategori',
                                      ),
                                      items: _kIssueCategories
                                          .map(
                                            (c) => DropdownMenuItem(
                                              value: c.$1,
                                              child: Text(
                                                c.$2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: submitting
                                          ? null
                                          : (v) => setSheetState(
                                                () => issueCategory =
                                                    v ?? 'BODY',
                                              ),
                                    ),
                                  ),
                                  const SizedBox(width: AppTokens.s2),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      initialValue: issuePriority,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        labelText: 'Prioritas',
                                      ),
                                      items: _kIssuePriorities
                                          .map(
                                            (p) => DropdownMenuItem(
                                              value: p.$1,
                                              child: Text(p.$2),
                                            ),
                                          )
                                          .toList(),
                                      onChanged: submitting
                                          ? null
                                          : (v) => setSheetState(
                                                () => issuePriority =
                                                    v ?? 'MEDIUM',
                                              ),
                                    ),
                                  ),
                                ],
                              ),
                              SwitchListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                activeThumbColor: AppTokens.overdue,
                                title: const Text(
                                  'Unit Tidak Layak Jalan (Unsafe to Drive)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTokens.overdue,
                                  ),
                                ),
                                value: isUnsafeToDrive,
                                onChanged: submitting
                                    ? null
                                    : (v) => setSheetState(
                                          () => isUnsafeToDrive = v,
                                        ),
                              ),
                            ],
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
                      const SizedBox(height: AppTokens.s3),
                      Container(
                        padding: const EdgeInsets.all(AppTokens.s3),
                        decoration: BoxDecoration(
                          color: postAllReady
                              ? AppTokens.availableSoft
                              : AppTokens.dueSoonSoft,
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                          border: Border.all(
                            color: postAllReady
                                ? AppTokens.available
                                : AppTokens.dueSoon.withValues(alpha: 0.45),
                          ),
                        ),
                        child: CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          activeColor: AppTokens.available,
                          value: postReadyConfirmed,
                          onChanged: (postAllReady && !submitting)
                              ? (v) => setSheetState(
                                    () => postReadyConfirmed = v ?? false,
                                  )
                              : null,
                          title: const Text(
                            'Saya pastikan 5 foto kondisi akhir (4 sisi + plat + odo/BBM bar) dan catatan kejadian di jalan sudah lengkap.',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTokens.s4),
                      FilledButton.icon(
                        onPressed:
                            (submitting || !postAllReady || !postReadyConfirmed)
                                ? null
                                : () async {
                                final odo =
                                    int.tryParse(odoCtrl.text.trim()) ?? 0;
                                if (odo < startOdo) {
                                  setSheetState(
                                    () => sheetErr =
                                        'KM akhir tidak boleh kurang dari KM awal ($startOdo km).',
                                  );
                                  return;
                                }
                                final photoList = <String>[
                                  for (final k in const [
                                    'FRONT',
                                    'LEFT',
                                    'BACK',
                                    'RIGHT',
                                    'ODOMETER_FUEL',
                                  ])
                                    if ((sidePhotos[k] ?? '').isNotEmpty)
                                      sidePhotos[k]!,
                                ];
                                final minPhotos = wf.isEmergency ? 1 : 5;
                                if (photoList.length < minPhotos) {
                                  setSheetState(
                                    () => sheetErr = wf.isEmergency
                                        ? 'Wajib ambil minimal 1 foto kondisi akhir kendaraan di parkiran.'
                                        : 'Wajib lengkapi 5 foto akhir (Depan+Plat, Samping Kiri, Belakang+Plat, Samping Kanan, serta Odo & BBM Bar).',
                                  );
                                  return;
                                }
                                if (reportIssue &&
                                    issueTitleCtrl.text.trim().isEmpty) {
                                  setSheetState(
                                    () => sheetErr =
                                        'Judul kerusakan / keluhan wajib diisi bila opsi Lapor Issue aktif.',
                                  );
                                  return;
                                }
                                final txId = const Uuid().v4();
                                final issueTxId = const Uuid().v4();
                                final etollVal =
                                    double.tryParse(etollCtrl.text.trim()) ?? 0;
                                setSheetState(() {
                                  submitting = true;
                                  sheetErr = null;
                                });
                                try {
                                  final api = ref.read(poolStationApiProvider);
                                  await api.submitSopPostCheckin(
                                    bookingId: wf.bookingId,
                                    odometerKm: odo,
                                    fuelLevelPct: fuelPct.round(),
                                    etollBalance: etollVal,
                                    photoUrls: photoList,
                                    notes: notesCtrl.text.trim(),
                                    driverClearanceStatus: clearanceStatus,
                                    postflightDamagePins: newPins,
                                    idempotencyKey: txId,
                                  );

                                  await _clearWizardDraft(
                                    draftKey,
                                    draftPhotoPaths,
                                  );

                                  var msg = clearanceStatus == 'NO_GO'
                                      ? 'Status NO GO tercatat — unit dikunci ke Maintenance & tiket kritis dibuat untuk GA.'
                                      : clearanceStatus == 'GO_WITH_DEFECT'
                                          ? 'Inspeksi akhir (GO + Defect) tersimpan — tiket temuan dibuat untuk GA. Serahkan kunci ke Pos Security.'
                                          : 'Inspeksi akhir tersimpan. Segera serahkan Kunci, STNK & E-Toll ke Pos Security.';
                                  if (reportIssue && wf.vehicleId.isNotEmpty) {
                                    try {
                                      await api.createVehicleIssue(
                                        vehicleId: wf.vehicleId,
                                        bookingId: wf.bookingId,
                                        category: issueCategory,
                                        title: issueTitleCtrl.text.trim(),
                                        description: notesCtrl.text.trim(),
                                        priority: issuePriority,
                                        isUnsafeToDrive: isUnsafeToDrive,
                                        odometerKm: odo,
                                        photoUrls: photoList,
                                        idempotencyKey: issueTxId,
                                      );
                                      msg =
                                          'Inspeksi akhir & laporan issue terkirim! Segera serahkan Kunci, STNK & E-Toll ke Pos Security.';
                                    } on ApiException catch (ie) {
                                      if (ie.isNetworkError) {
                                        await ref
                                            .read(offlineSyncProvider.notifier)
                                            .enqueueTransaction(
                                              clientTxId: issueTxId,
                                              bookingId: wf.bookingId,
                                              actionType: 'ISSUE_REPORT',
                                              endpoint: '/issues',
                                              payload: <String, dynamic>{
                                                'vehicle_id': wf.vehicleId,
                                                'booking_id': wf.bookingId,
                                                'source': 'DRIVER_REPORT',
                                                'category': issueCategory,
                                                'title':
                                                    issueTitleCtrl.text.trim(),
                                                'description':
                                                    notesCtrl.text.trim(),
                                                'priority': issuePriority,
                                                'is_unsafe_to_drive':
                                                    isUnsafeToDrive,
                                                'odometer_km': odo,
                                                'photo_urls': const <String>[],
                                              },
                                            );
                                        msg =
                                            'Inspeksi akhir terkirim; laporan issue Tersimpan Offline.';
                                      } else {
                                        msg =
                                            'Inspeksi akhir tersimpan, tetapi laporan issue gagal dikirim. Laporkan manual via tab Insiden.';
                                      }
                                    } catch (_) {
                                      msg =
                                          'Inspeksi akhir tersimpan, tetapi laporan issue gagal dikirim. Laporkan manual via tab Insiden.';
                                    }
                                  }

                                  if (ctx.mounted) Navigator.of(ctx).pop(msg);
                                } on ApiException catch (e) {
                                  if (e.isNetworkError) {
                                    final mediaDrafts = <OfflineMediaDraft>[];
                                    for (final entry in sidePhotos.entries) {
                                      final path =
                                          await OfflineDb.persistDataUrlToAppDocs(
                                        entry.value,
                                        prefix:
                                            'post_${entry.key.toLowerCase()}',
                                      );
                                      if (path != null) {
                                        mediaDrafts.add(
                                          OfflineMediaDraft(
                                            localFilePath: path,
                                            category: 'BODY_${entry.key}',
                                          ),
                                        );
                                      }
                                    }
                                    await ref
                                        .read(offlineSyncProvider.notifier)
                                        .enqueueTransaction(
                                          clientTxId: txId,
                                          bookingId: wf.bookingId,
                                          actionType: 'POST_CHECKIN',
                                          endpoint:
                                              '/sop/bookings/${wf.bookingId}/post-checkin',
                                          payload: <String, dynamic>{
                                            'odometer_km': odo,
                                            'fuel_level_pct': fuelPct.round(),
                                            'etoll_balance': etollVal,
                                            'photo_urls': const <String>[],
                                            'driver_clearance_status':
                                                clearanceStatus,
                                            'postflight_damage_pins': newPins
                                                .map((p) => p.toJson())
                                                .toList(),
                                            if (notesCtrl.text
                                                .trim()
                                                .isNotEmpty)
                                              'notes': notesCtrl.text.trim(),
                                          },
                                          media: mediaDrafts,
                                        );
                                    await _clearWizardDraft(
                                      draftKey,
                                      draftPhotoPaths,
                                    );
                                    if (reportIssue &&
                                        wf.vehicleId.isNotEmpty) {
                                      await ref
                                          .read(offlineSyncProvider.notifier)
                                          .enqueueTransaction(
                                            clientTxId: issueTxId,
                                            bookingId: wf.bookingId,
                                            actionType: 'ISSUE_REPORT',
                                            endpoint: '/issues',
                                            payload: <String, dynamic>{
                                              'vehicle_id': wf.vehicleId,
                                              'booking_id': wf.bookingId,
                                              'source': 'DRIVER_REPORT',
                                              'category': issueCategory,
                                              'title':
                                                  issueTitleCtrl.text.trim(),
                                              'description':
                                                  notesCtrl.text.trim(),
                                              'priority': issuePriority,
                                              'is_unsafe_to_drive':
                                                  isUnsafeToDrive,
                                              'odometer_km': odo,
                                              'photo_urls': const <String>[],
                                            },
                                          );
                                    }
                                    if (ctx.mounted) {
                                      Navigator.of(ctx).pop(
                                        'Tersimpan Offline — akan disinkronkan otomatis saat sinyal kembali.',
                                      );
                                    }
                                    return;
                                  }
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
    issueTitleCtrl.dispose();

    if (resultMsg != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.primary,
          content: Text(resultMsg),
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
    showGatePassQrSheet(
      context,
      code: wf.bookingCode,
      qrToken: wf.gatePassQr ?? 'GP-${wf.bookingCode}',
      title: wf.plateNumber,
      subtitle: '${wf.plateNumber} — ${wf.vehicleName}',
      requesterName: wf.requesterName,
      destination: wf.destination,
      qrBytes: wf.qrImageBytes,
      gateCheckoutAt: wf.gateCheckoutAt,
      onRefresh: _load,
    );
  }

  void _showAssignmentQrSheet(DriverAssignmentModel da) {
    showGatePassQrSheet(
      context,
      code: da.assignmentCode,
      qrToken: da.gatePassQr ?? 'GP-${da.assignmentCode}',
      title: da.assignmentCode,
      subtitle: da.vehicleNote,
      requesterName: da.requesterName,
      destination: da.destination,
      qrBytes: da.qrImageBytes,
      gateCheckoutAt: da.gateCheckoutAt,
      gateCheckoutByName: da.gateCheckoutByName,
      isNonPool: true,
      onRefresh: _load,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Auto-refresh ke tahap Parkiran segera setelah backend mengembalikan should_stop_gps=true.
    ref.listen<int>(
      driverGpsTrackerProvider.select((s) => s.autoStopSignal),
      (prev, next) {
        if (next > (prev ?? 0)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: AppTokens.primary,
              content: Text(
                'Mobil tercatat masuk gerbang! GPS berhenti otomatis — silakan isi Inspeksi Akhir.',
              ),
            ),
          );
          _load();
        }
      },
    );

    // Auto-refresh saat ada notifikasi penugasan baru masuk (ala Ojol).
    ref.listen<int>(
      driverNotificationProvider.select((s) => s.newAlertPulse),
      (prev, next) {
        if (next > (prev ?? 0)) {
          final nState = ref.read(driverNotificationProvider);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: AppTokens.primary,
              content: Text(
                nState.latestAlertTitle ??
                    'Penugasan baru masuk — segera konfirmasi!',
              ),
            ),
          );
          _load();
        }
      },
    );

    final gps = ref.watch(driverGpsTrackerProvider);
    final activeTripState = ref.watch(activeTripProvider);
    final runningTrips = activeTripState.runningTrips;
    final notif = ref.watch(driverNotificationProvider);
    final session = ref.watch(sessionProvider);
    final comp = _compliance;
    final openIncidents = (comp?.recentIncidents ?? const [])
        .where((e) => e.auditStatus == 'OPEN')
        .toList();
    final pendingPool = _workflows.where((w) => w.needsDriverAck).toList();
    final pendingAssignments =
        _assignments.where((a) => a.needsDriverAck).toList();
    final pendingAckTotal = pendingPool.length + pendingAssignments.length;

    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // MedServ Deep Teal Hero Header + Notification Bell + GPS Tracker Card
          Stack(
            children: [
              Container(
                height: 112,
                width: double.infinity,
                color: AppTokens.primary,
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s2,
                  AppTokens.s3,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Halo, ${session.fullName.split(' ').first}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppTokens.surface,
                                ),
                              ),
                              Text(
                                gps.isTracking
                                    ? 'Status: Sedang Dalam Perjalanan'
                                    : pendingAckTotal > 0
                                        ? 'Ada $pendingAckTotal penugasan perlu konfirmasi'
                                        : 'Status: Siap Menerima Penugasan',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppTokens.primarySoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Notifikasi Penugasan',
                          onPressed: () => showDriverNotificationSheet(
                            context: context,
                            ref: ref,
                          ),
                          icon: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              const Icon(
                                Icons.notifications_rounded,
                                color: AppTokens.surface,
                                size: 24,
                              ),
                              if (notif.unreadCount > 0 || pendingAckTotal > 0)
                                Positioned(
                                  right: -4,
                                  top: -4,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTokens.decline,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: AppTokens.primary,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Text(
                                      '${notif.unreadCount > 0 ? notif.unreadCount : pendingAckTotal}',
                                      style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: AppTokens.surface,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _HeaderStatChip(
                          label: 'Konfirmasi',
                          value: '$pendingAckTotal',
                          urgent: pendingAckTotal > 0,
                        ),
                        const SizedBox(width: 8),
                        _HeaderStatChip(
                          label: 'Pool Aktif',
                          value: '${_workflows.length}',
                        ),
                        const SizedBox(width: 8),
                        _HeaderStatChip(
                          label: 'Direksi',
                          value: '${_assignments.length}',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  92,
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
                                  gps.trackingDisabledByPolicy
                                      ? 'Pelacakan GPS Nonaktif (Kebijakan Admin)'
                                      : gps.isTracking
                                          ? (gps.watchdogMode == 'SHADOW_LOG_ONLY'
                                              ? 'GPS Aktif (Mode Uji Coba)'
                                              : 'GPS Perjalanan AKTIF (Foreground)')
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
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                gps.warningMessage!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.overdue,
                                ),
                              ),
                              if (gps.isServiceDisabled ||
                                  gps.isPermissionDeniedForever) ...[
                                const SizedBox(height: AppTokens.s1),
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 30),
                                    foregroundColor: AppTokens.overdue,
                                  ),
                                  onPressed: () {
                                    final notifier = ref.read(
                                      driverGpsTrackerProvider.notifier,
                                    );
                                    if (gps.isPermissionDeniedForever) {
                                      notifier.openAppSettings();
                                    } else {
                                      notifier.openLocationSettings();
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.settings_rounded,
                                    size: 14,
                                  ),
                                  label: Text(
                                    gps.isPermissionDeniedForever
                                        ? 'Buka Pengaturan Izin Aplikasi'
                                        : 'Buka Pengaturan GPS',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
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
                // Banner Perjalanan Berjalan Persisten (tetap muncul walau app di-close & dibuka ulang)
                if (runningTrips.isNotEmpty) ...[
                  for (final trip in runningTrips) ...[
                    _ActiveTripTimerBanner(trip: trip),
                    const SizedBox(height: AppTokens.s2),
                  ],
                  const SizedBox(height: AppTokens.s1),
                ],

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

                // Hero Cards: Konfirmasi Penugasan Baru ala Ojol
                if (!_loading && pendingAckTotal > 0) ...[
                  Row(
                    children: [
                      const Icon(
                        Icons.notifications_active_rounded,
                        size: 18,
                        color: AppTokens.decline,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Menunggu Konfirmasi Anda ($pendingAckTotal)',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s2),
                  for (final wf in pendingPool) ...[
                    _PendingAckHeroCard(
                      isEmergency: wf.isEmergency,
                      badgeText: wf.isEmergency
                          ? 'DARURAT · BREAK-GLASS'
                          : 'MOBIL POOL',
                      title: '${wf.plateNumber} — ${wf.vehicleName}',
                      subtitle: '${wf.bookingCode} · ${wf.requesterName}',
                      destination: wf.destination,
                      scheduleText:
                          '${_fmtDateTime(wf.startTime)} s/d ${_fmtDateTime(wf.endTime)}',
                      busy: _ackingTaskId == wf.bookingId,
                      canAppeal: wf.canAppeal,
                      onTap: () => showPoolTaskDetailSheet(
                        context,
                        wf: wf,
                        activeTrip: activeTripState.find(
                          'POOL_BOOKING',
                          wf.bookingId,
                        ),
                        onConfirm: _ackingTaskId == wf.bookingId
                            ? null
                            : () => _acknowledgeTask(
                                  'pool',
                                  wf.bookingId,
                                  wf.bookingCode,
                                ),
                        onAppeal: wf.canAppeal && _ackingTaskId != wf.bookingId
                            ? () async {
                                final ok = await showDriverAppealSheet(
                                  context: context,
                                  ref: ref,
                                  taskKind: 'pool',
                                  taskId: wf.bookingId,
                                  taskTitle: wf.bookingCode,
                                  taskSubtitle: wf.destination,
                                );
                                if (ok && mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppTokens.maintenance,
                                      content: Text(
                                        'Banding penugasan dikirim ke Admin GA.',
                                      ),
                                    ),
                                  );
                                  await _load();
                                }
                              }
                            : null,
                        onOpenPdf: () => context.push(
                          '/bookings/${wf.bookingId}/document?type=SURAT_JALAN',
                        ),
                      ),
                      onConfirm: () => _acknowledgeTask(
                        'pool',
                        wf.bookingId,
                        wf.bookingCode,
                      ),
                      onAppeal: () async {
                        final ok = await showDriverAppealSheet(
                          context: context,
                          ref: ref,
                          taskKind: 'pool',
                          taskId: wf.bookingId,
                          taskTitle: wf.bookingCode,
                          taskSubtitle: wf.destination,
                        );
                        if (ok && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppTokens.maintenance,
                              content: Text(
                                'Banding penugasan dikirim ke Admin GA.',
                              ),
                            ),
                          );
                          await _load();
                        }
                      },
                    ),
                    const SizedBox(height: AppTokens.s2),
                  ],
                  for (final da in pendingAssignments) ...[
                    _PendingAckHeroCard(
                      isEmergency: false,
                      badgeText: 'NON-POOL DIREKSI',
                      title: '${da.requesterName} · ${da.vehicleNote}',
                      subtitle: da.assignmentCode,
                      destination: da.destination,
                      scheduleText:
                          '${_fmtDateTime(da.startTime)} s/d ${_fmtDateTime(da.endTime)}',
                      busy: _ackingTaskId == da.id,
                      canAppeal: da.canAppeal,
                      onTap: () => showDriverAssignmentDetailSheet(
                        context,
                        assignment: da,
                        activeTrip: activeTripState.find(
                          'DRIVER_ASSIGNMENT',
                          da.id,
                        ),
                        onConfirm: _ackingTaskId == da.id
                            ? null
                            : () => _acknowledgeTask(
                                  'assignment',
                                  da.id,
                                  da.assignmentCode,
                                ),
                        onAppeal: da.canAppeal && _ackingTaskId != da.id
                            ? () async {
                                final ok = await showDriverAppealSheet(
                                  context: context,
                                  ref: ref,
                                  taskKind: 'assignment',
                                  taskId: da.id,
                                  taskTitle: da.assignmentCode,
                                  taskSubtitle:
                                      '${da.requesterName} · ${da.destination}',
                                );
                                if (ok && mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppTokens.maintenance,
                                      content: Text(
                                        'Banding penugasan direksi dikirim ke Admin GA.',
                                      ),
                                    ),
                                  );
                                  await _load();
                                }
                              }
                            : null,
                      ),
                      onConfirm: () => _acknowledgeTask(
                        'assignment',
                        da.id,
                        da.assignmentCode,
                      ),
                      onAppeal: () async {
                        final ok = await showDriverAppealSheet(
                          context: context,
                          ref: ref,
                          taskKind: 'assignment',
                          taskId: da.id,
                          taskTitle: da.assignmentCode,
                          taskSubtitle:
                              '${da.requesterName} · ${da.destination}',
                        );
                        if (ok && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: AppTokens.maintenance,
                              content: Text(
                                'Banding penugasan direksi dikirim ke Admin GA.',
                              ),
                            ),
                          );
                          await _load();
                        }
                      },
                    ),
                    const SizedBox(height: AppTokens.s2),
                  ],
                  const SizedBox(height: AppTokens.s2),
                ],

                // Quick Shortcut Strip: Jadwal & Biaya Nota
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/driver/schedule'),
                        icon: const Icon(Icons.calendar_month_rounded, size: 16),
                        label: const Text(
                          'Jadwal & Banding',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppTokens.s2),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.go('/driver/expenses'),
                        icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                        label: const Text(
                          'Biaya & Foto Nota',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s3),

                // Switcher: Tugas Aktif vs Riwayat Pekerjaan Selesai
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppTokens.subtle,
                    borderRadius: BorderRadius.circular(AppTokens.rMd),
                    border: Border.all(color: AppTokens.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _ViewSegmentButton(
                          label:
                              'Tugas Aktif (${_workflows.length + _assignments.length})',
                          selected: _tasksView == 'ACTIVE',
                          onTap: () => setState(() => _tasksView = 'ACTIVE'),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _ViewSegmentButton(
                          label:
                              'Riwayat Selesai (${_history.summary.totalCompleted})',
                          selected: _tasksView == 'HISTORY',
                          onTap: () => setState(() => _tasksView = 'HISTORY'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTokens.s3),

                if (_tasksView == 'HISTORY') ...[
                  _DriverHistorySection(
                    history: _history,
                    filter: _historyFilter,
                    onFilterChanged: (f) => setState(() => _historyFilter = f),
                    fmtDateTime: _fmtDateTime,
                    onOpenPdf: (bookingId) => context.push(
                      '/bookings/$bookingId/document?type=SURAT_JALAN',
                    ),
                  ),
                ] else ...[
                // Section 1: Tugas Perjalanan Kendaraan Pool (SOP v2.7)
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Tugas Perjalanan Pool (SOP v2.7)',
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
                      child:
                          CircularProgressIndicator(color: AppTokens.primary),
                    ),
                  )
                else if (_workflows.isEmpty)
                  const AppCard(
                    child: Text(
                      'Belum ada tugas kendaraan pool APPROVED atau CHECKED_OUT untuk Anda saat ini. Tarik ke bawah untuk menyegarkan.',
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
                      activeTrip: activeTripState.find(
                        'POOL_BOOKING',
                        wf.bookingId,
                      ),
                      fmtDateTime: _fmtDateTime,
                      onTap: () => showPoolTaskDetailSheet(
                        context,
                        wf: wf,
                        activeTrip: activeTripState.find(
                          'POOL_BOOKING',
                          wf.bookingId,
                        ),
                        onConfirm: wf.needsDriverAck
                            ? () => _acknowledgeTask(
                                  'pool',
                                  wf.bookingId,
                                  wf.bookingCode,
                                )
                            : null,
                        onAppeal: wf.needsDriverAck && wf.canAppeal
                            ? () async {
                                final ok = await showDriverAppealSheet(
                                  context: context,
                                  ref: ref,
                                  taskKind: 'pool',
                                  taskId: wf.bookingId,
                                  taskTitle: wf.bookingCode,
                                  taskSubtitle: wf.destination,
                                );
                                if (ok && mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppTokens.maintenance,
                                      content: Text(
                                        'Banding penugasan dikirim ke Admin GA.',
                                      ),
                                    ),
                                  );
                                  await _load();
                                }
                              }
                            : null,
                        onPreCheckout: () => _openPreCheckoutSheet(wf),
                        onShowLargeQr: () => _showLargeQrDialog(wf),
                        onPostCheckin: () => _openPostCheckinSheet(wf),
                        onAddExpense: () => _openExpenseSheet(wf),
                        onOpenPdf: () => context.push(
                          '/bookings/${wf.bookingId}/document?type=SURAT_JALAN',
                        ),
                      ),
                      onPreCheckout: () => _openPreCheckoutSheet(wf),
                      onShowLargeQr: () => _showLargeQrDialog(wf),
                      onPostCheckin: () => _openPostCheckinSheet(wf),
                      onAddExpense: () => _openExpenseSheet(wf),
                      onOpenExpensesPage: () => context.go('/driver/expenses'),
                      onOpenPdf: () => context.push(
                        '/bookings/${wf.bookingId}/document?type=SURAT_JALAN',
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                  ],

                // Section 2: Penugasan Non-Pool (Mobil Pribadi Direksi)
                if (!_loading && _assignments.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.s2),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Penugasan Non-Pool (Mobil Pribadi Direksi)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '${_assignments.length} aktif',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s3),
                  for (final da in _assignments) ...[
                    _DriverAssignmentCard(
                      assignment: da,
                      activeTrip: activeTripState.find(
                        'DRIVER_ASSIGNMENT',
                        da.id,
                      ),
                      fmtDateTime: _fmtDateTime,
                      updating: _updatingAssignmentId == da.id,
                      onTap: () => showDriverAssignmentDetailSheet(
                        context,
                        assignment: da,
                        activeTrip: activeTripState.find(
                          'DRIVER_ASSIGNMENT',
                          da.id,
                        ),
                        onConfirm: da.needsDriverAck
                            ? () => _acknowledgeTask(
                                  'assignment',
                                  da.id,
                                  da.assignmentCode,
                                )
                            : null,
                        onAppeal: da.needsDriverAck && da.canAppeal
                            ? () async {
                                final ok = await showDriverAppealSheet(
                                  context: context,
                                  ref: ref,
                                  taskKind: 'assignment',
                                  taskId: da.id,
                                  taskTitle: da.assignmentCode,
                                  taskSubtitle:
                                      '${da.requesterName} · ${da.destination}',
                                );
                                if (ok && mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      backgroundColor: AppTokens.maintenance,
                                      content: Text(
                                        'Banding penugasan direksi dikirim ke Admin GA.',
                                      ),
                                    ),
                                  );
                                  await _load();
                                }
                              }
                            : null,
                        onStart: () => _confirmStartAssignmentWithChecklist(da),
                        onComplete: () => _openCompleteAssignmentSheet(da),
                        onShowQr: () => _showAssignmentQrSheet(da),
                      ),
                      onStart: () => _confirmStartAssignmentWithChecklist(da),
                      onComplete: () => _openCompleteAssignmentSheet(da),
                      onShowQr: () => _showAssignmentQrSheet(da),
                    ),
                    const SizedBox(height: AppTokens.s3),
                  ],
                ],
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
    required this.activeTrip,
    required this.fmtDateTime,
    required this.onTap,
    required this.onPreCheckout,
    required this.onShowLargeQr,
    required this.onPostCheckin,
    required this.onAddExpense,
    required this.onOpenExpensesPage,
    required this.onOpenPdf,
  });

  final SopWorkflowModel wf;
  final ActiveTripRecord? activeTrip;
  final String Function(DateTime?) fmtDateTime;
  final VoidCallback onTap;
  final VoidCallback onPreCheckout;
  final VoidCallback onShowLargeQr;
  final VoidCallback onPostCheckin;
  final VoidCallback onAddExpense;
  final VoidCallback onOpenExpensesPage;
  final VoidCallback onOpenPdf;

  Widget _buildKeyReturnCountdown(SopWorkflowModel wf) {
    final returnedAt = wf.gateReturnedAt;
    if (returnedAt == null || wf.keysReturnedAt != null) {
      return const SizedBox.shrink();
    }
    final elapsedMin = DateTime.now().difference(returnedAt).inMinutes;
    final timeoutMin = wf.keyReturnTimeoutMinutes;
    final remainingMin = timeoutMin - elapsedMin;

    final Color bg;
    final Color fg;
    final IconData icon;
    final String text;

    if (remainingMin <= 0) {
      bg = AppTokens.overdueSoft;
      fg = AppTokens.overdue;
      icon = Icons.alarm_off_rounded;
      text =
          'TERLAMBAT +${elapsedMin - timeoutMin} menit! Segera serahkan Kunci, STNK & E-Toll ke Pos Security.';
    } else if (remainingMin <= 5) {
      bg = AppTokens.dueSoonSoft;
      fg = AppTokens.maintenance;
      icon = Icons.alarm_rounded;
      text =
          'Segera serahkan kunci! Sisa $remainingMin / $timeoutMin menit sebelum alarm Pos Security.';
    } else {
      bg = AppTokens.primarySoft;
      fg = AppTokens.primary;
      icon = Icons.timer_outlined;
      text =
          'Batas serah kunci ke Pos Security: sisa $remainingMin / $timeoutMin menit.';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.s2),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.s3,
          vertical: AppTokens.s2,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppTokens.rSm),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: AppTokens.s2),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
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
    final qrBytes = wf.qrImageBytes;

    return AppCard(
      onTap: onTap,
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
              AppStatusChip(
                status: wf.isScheduledLocked
                    ? 'SCHEDULED'
                    : wf.isReadyToStartTask
                        ? 'APPROVED'
                        : wf.bookingStatus,
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTokens.textMuted,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              if (wf.isEmergency)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTokens.overdueSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'BREAK-GLASS DARURAT',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.overdue,
                    ),
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'SOP NORMAL (H-${wf.preCheckoutGraceMinutes}m)',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.primary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: driverAckBackground(wf.driverAckStatus),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  driverAckLabel(wf.driverAckStatus),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: driverAckForeground(wf.driverAckStatus),
                  ),
                ),
              ),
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

          // Enterprise 5-stage SOP stepper
          _SopFiveStageStepper(wf: wf),
          const SizedBox(height: AppTokens.s3),

          // Tahap 1: Konfirmasi -> Terjadwalkan (terkunci) -> Mulai Tugas di Hari-H (Ceklist & QR)
          if (wf.needsPreCheckout) ...[
            if (!wf.isDriverConfirmed && !wf.isEmergency) ...[
              Container(
                padding: const EdgeInsets.all(AppTokens.s3),
                margin: const EdgeInsets.only(bottom: AppTokens.s2),
                decoration: BoxDecoration(
                  color: AppTokens.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                ),
                child: const Text(
                  'Konfirmasi terima penugasan di atas agar status berubah menjadi Terjadwalkan & terkunci di jadwal booking Anda.',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppTokens.primary,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: null,
                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                label: const Text('Menunggu Konfirmasi Terima'),
              ),
            ] else if (!wf.canStartPreCheckout) ...[
              Container(
                padding: const EdgeInsets.all(AppTokens.s3),
                margin: const EdgeInsets.only(bottom: AppTokens.s2),
                decoration: BoxDecoration(
                  color: AppTokens.dueSoonSoft,
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                  border: Border.all(
                    color: AppTokens.dueSoon.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.event_available_rounded,
                      size: 16,
                      color: AppTokens.maintenance,
                    ),
                    const SizedBox(width: AppTokens.s2),
                    Expanded(
                      child: Text(
                        wf.preCheckoutLockedReason ??
                            'Terjadwalkan & terkunci — tombol Mulai Tugas aktif pada tanggal jadwal (${wf.startTime != null ? DateFormat("dd MMM yyyy").format(wf.startTime!.toLocal()) : "-"}).',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppTokens.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: null,
                icon: const Icon(Icons.event_available_rounded, size: 18),
                label: Text(
                  'Terjadwalkan · ${wf.startTime != null ? DateFormat("dd MMM yyyy").format(wf.startTime!.toLocal()) : "-"}',
                ),
              ),
            ] else
              FilledButton.icon(
                onPressed: onPreCheckout,
                icon: Icon(
                  wf.isEmergency
                      ? Icons.flash_on_rounded
                      : Icons.play_arrow_rounded,
                  size: 18,
                ),
                label: Text(
                  wf.isEmergency
                      ? 'Mulai Tugas Darurat (Break-Glass)'
                      : 'Mulai Tugas — Ceklist Kesiapan Kendaraan',
                ),
              ),
          ],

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

          // Tahap 3: Sedang dalam perjalanan (Timer persisten + GPS aktif di Foreground)
          if (wf.isOnTrip) ...[
            if (activeTrip != null || wf.gateCheckoutAt != null)
              Container(
                margin: const EdgeInsets.only(bottom: AppTokens.s2),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s3,
                  vertical: AppTokens.s2,
                ),
                decoration: BoxDecoration(
                  color: AppTokens.availableSoft,
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                  border: Border.all(
                    color: AppTokens.available.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.timer_rounded,
                      size: 18,
                      color: AppTokens.available,
                    ),
                    const SizedBox(width: AppTokens.s2),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Timer Perjalanan Berjalan',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.available,
                            ),
                          ),
                          if (wf.gateCheckoutAt != null)
                            Text(
                              'Jam Keluar Pool: ${fmtDateTime(wf.gateCheckoutAt)} WIB',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: AppTokens.textSecondary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          Text(
                            formatElapsedTripDuration(
                              activeTrip?.startedAt ?? wf.gateCheckoutAt!,
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTokens.textPrimary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Text(
                      'Aktif s/d\nCheck-In',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.available,
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                'Kendaraan sedang jalan · Status & timer tetap berjalan walau aplikasi ditutup. Timer & GPS berhenti otomatis saat scan Check-In masuk pool di Pos Security (QR unit: ${wf.vehicleQrCode}).',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTokens.primary,
                ),
              ),
            ),
            const SizedBox(height: AppTokens.s2),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onShowLargeQr,
                    icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                    label: const Text('QR Security'),
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onOpenExpensesPage,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                    label: const Text('Foto Nota'),
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onOpenPdf,
                    icon: const Icon(Icons.description_outlined, size: 16),
                    label: const Text('Surat Jalan'),
                  ),
                ),
              ],
            ),
          ],

          // Tahap 4: Mobil sudah masuk gerbang -> timer berhenti & isi inspeksi akhir di parkiran
          if (wf.canStartPostCheckin) ...[
            if (wf.gateCheckoutAt != null && wf.gateReturnedAt != null)
              Container(
                margin: const EdgeInsets.only(bottom: AppTokens.s2),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s3,
                  vertical: AppTokens.s2,
                ),
                decoration: BoxDecoration(
                  color: AppTokens.availableSoft,
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.timer_off_rounded,
                      size: 16,
                      color: AppTokens.available,
                    ),
                    const SizedBox(width: AppTokens.s2),
                    Expanded(
                      child: Text(
                        'Check-In pool berhasil · Timer berhenti (Total: ${formatElapsedTripDuration(wf.gateCheckoutAt!, wf.gateReturnedAt)})',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.available,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _buildKeyReturnCountdown(wf),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: onPostCheckin,
                    icon: const Icon(Icons.fact_check_rounded, size: 18),
                    label: const Text('4. Isi Inspeksi Akhir & Foto 4 Sisi'),
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onAddExpense,
                    icon: const Icon(Icons.local_gas_station_rounded, size: 16),
                    label: const Text('BBM/Tol'),
                  ),
                ),
              ],
            ),
          ],

          // Tahap 5: Inspeksi selesai -> serahkan kunci fisik ke Pos Security
          if (wf.awaitingKeyHandover) ...[
            _buildKeyReturnCountdown(wf),
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.maintenanceSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: const Text(
                'Menunggu Pos Security konfirmasi serah kunci fisik (STNK & E-Toll) agar tugas berstatus SELESAI.',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.maintenance,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DriverAssignmentCard extends StatelessWidget {
  const _DriverAssignmentCard({
    required this.assignment,
    required this.activeTrip,
    required this.fmtDateTime,
    required this.updating,
    required this.onTap,
    required this.onStart,
    required this.onComplete,
    required this.onShowQr,
  });

  final DriverAssignmentModel assignment;
  final ActiveTripRecord? activeTrip;
  final String Function(DateTime?) fmtDateTime;
  final bool updating;
  final VoidCallback onTap;
  final VoidCallback onStart;
  final VoidCallback onComplete;
  final VoidCallback onShowQr;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  color: AppTokens.bookedSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_pin_circle_outlined,
                  size: 18,
                  color: AppTokens.booked,
                ),
              ),
              const SizedBox(width: AppTokens.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assignment.requesterName,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    Text(
                      '${assignment.assignmentCode}'
                      '${assignment.requesterDepartment != null ? " · ${assignment.requesterDepartment}" : ""}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              AppStatusChip(
                status: assignment.isInProgress
                    ? 'IN_USE'
                    : assignment.isScheduledLocked
                        ? 'SCHEDULED'
                        : assignment.needsDriverAck
                            ? 'PENDING'
                            : 'BOOKED',
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTokens.textMuted,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s2),
          Text(
            'Kendaraan: ${assignment.vehicleNote}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTokens.textPrimary,
            ),
          ),
          Text(
            'Tujuan: ${assignment.destination}',
            style: const TextStyle(
              fontSize: 12,
              color: AppTokens.textSecondary,
            ),
          ),
          Text(
            'Jadwal: ${fmtDateTime(assignment.startTime)} s/d ${fmtDateTime(assignment.endTime)}',
            style: const TextStyle(
              fontSize: 11,
              color: AppTokens.textMuted,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (assignment.notes != null && assignment.notes!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Catatan: ${assignment.notes}',
              style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
                color: AppTokens.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: AppTokens.s3),
          if (assignment.isScheduled) ...[
            if (!assignment.isDriverConfirmed)
              FilledButton.icon(
                onPressed: null,
                icon: const Icon(Icons.lock_outline_rounded, size: 18),
                label: const Text('Konfirmasi Terima Terlebih Dahulu'),
              )
            else if (!assignment.isScheduledDayReached)
              FilledButton.icon(
                onPressed: null,
                icon: const Icon(Icons.event_available_rounded, size: 18),
                label: Text(
                  'Terjadwalkan · ${assignment.startTime != null ? DateFormat("dd MMM yyyy").format(assignment.startTime!.toLocal()) : "-"}',
                ),
              )
            else
              FilledButton.icon(
                onPressed: updating ? null : onStart,
                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                label: Text(updating ? 'Memproses...' : 'Mulai Tugas'),
              ),
          ] else if (assignment.isInProgress) ...[
            Container(
              margin: const EdgeInsets.only(bottom: AppTokens.s2),
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s3,
                vertical: AppTokens.s2,
              ),
              decoration: BoxDecoration(
                color: assignment.gateCheckoutAt != null
                    ? AppTokens.availableSoft
                    : AppTokens.dueSoonSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
                border: Border.all(
                  color: assignment.gateCheckoutAt != null
                      ? AppTokens.available.withValues(alpha: 0.35)
                      : AppTokens.dueSoon.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    assignment.gateCheckoutAt != null
                        ? Icons.verified_rounded
                        : Icons.qr_code_2_rounded,
                    size: 16,
                    color: assignment.gateCheckoutAt != null
                        ? AppTokens.available
                        : AppTokens.maintenance,
                  ),
                  const SizedBox(width: AppTokens.s2),
                  Expanded(
                    child: Text(
                      assignment.gateCheckoutAt != null
                          ? 'Keluar Pool: ${fmtDateTime(assignment.gateCheckoutAt)} WIB'
                          : 'Menunggu Scan Pos Security · ${assignment.gatePassQr ?? 'GP-${assignment.assignmentCode}'}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: assignment.gateCheckoutAt != null
                            ? AppTokens.available
                            : AppTokens.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (activeTrip != null)
              Container(
                margin: const EdgeInsets.only(bottom: AppTokens.s2),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s3,
                  vertical: AppTokens.s2,
                ),
                decoration: BoxDecoration(
                  color: AppTokens.availableSoft,
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.timer_rounded,
                      size: 18,
                      color: AppTokens.available,
                    ),
                    const SizedBox(width: AppTokens.s2),
                    Text(
                      'Durasi Jalan: ${formatElapsedTripDuration(activeTrip!.startedAt)}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onShowQr,
                    icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                    label: const Text('QR Security'),
                  ),
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: updating ? null : onComplete,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTokens.available,
                      foregroundColor: AppTokens.surface,
                    ),
                    icon: const Icon(Icons.check_circle_rounded, size: 18),
                    label: Text(
                      updating ? 'Memproses...' : 'Check-In / Selesai',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ViewSegmentButton extends StatelessWidget {
  const _ViewSegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTokens.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(AppTokens.rSm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.rSm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: selected ? AppTokens.surface : AppTokens.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _DriverHistorySection extends StatelessWidget {
  const _DriverHistorySection({
    required this.history,
    required this.filter,
    required this.onFilterChanged,
    required this.fmtDateTime,
    required this.onOpenPdf,
  });

  final DriverJobHistoryResponse history;
  final String filter;
  final ValueChanged<String> onFilterChanged;
  final String Function(DateTime?) fmtDateTime;
  final ValueChanged<String> onOpenPdf;

  String _fmtDuration(int? mins) {
    if (mins == null || mins <= 0) return '-';
    final days = mins ~/ 1440;
    final hours = (mins % 1440) ~/ 60;
    final rem = mins % 60;
    if (days > 0) return '${days}h ${hours}j ${rem}m';
    if (hours > 0) return '${hours}j ${rem}m';
    return '$rem mnt';
  }

  @override
  Widget build(BuildContext context) {
    final s = history.summary;
    final filtered = history.items.where((it) {
      if (filter == 'COMPLETED') return it.isCompleted;
      if (filter == 'CANCELLED') return !it.isCompleted;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _HistoryMiniKpi(
                label: 'Selesai',
                value: '${s.totalCompleted}',
                color: AppTokens.available,
              ),
            ),
            const SizedBox(width: AppTokens.s2),
            Expanded(
              child: _HistoryMiniKpi(
                label: 'Total KM',
                value: '${s.totalDistanceKm} km',
                color: AppTokens.booked,
              ),
            ),
            const SizedBox(width: AppTokens.s2),
            Expanded(
              child: _HistoryMiniKpi(
                label: 'Durasi',
                value: _fmtDuration(s.totalDurationMinutes),
                color: AppTokens.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.s3),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text('Semua (${history.items.length})'),
              selected: filter == 'ALL',
              selectedColor: AppTokens.primarySoft,
              onSelected: (_) => onFilterChanged('ALL'),
            ),
            ChoiceChip(
              label: Text('Selesai (${s.totalCompleted})'),
              selected: filter == 'COMPLETED',
              selectedColor: AppTokens.availableSoft,
              onSelected: (_) => onFilterChanged('COMPLETED'),
            ),
            ChoiceChip(
              label: Text('Dibatalkan (${s.totalCancelled})'),
              selected: filter == 'CANCELLED',
              selectedColor: AppTokens.overdueSoft,
              onSelected: (_) => onFilterChanged('CANCELLED'),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.s3),
        if (filtered.isEmpty)
          const AppCard(
            child: Text(
              'Belum ada riwayat pekerjaan supir pada filter ini.',
              style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
            ),
          )
        else
          for (final it in filtered) ...[
            AppCard(
              onTap: () => showDriverHistoryDetailSheet(
                context,
                item: it,
                onOpenPdf: it.isPool ? () => onOpenPdf(it.taskId) : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: it.isPool
                              ? AppTokens.bookedSoft
                              : AppTokens.dueSoonSoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          it.isPool ? 'MOBIL POOL' : 'NON-POOL',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: it.isPool
                                ? AppTokens.booked
                                : AppTokens.maintenance,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          it.taskCode,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textSecondary,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      AppStatusChip(status: it.status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    it.vehicleLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                  Text(
                    '${it.requesterName} → ${it.destination}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${fmtDateTime(it.actualStartAt ?? it.startTime)} · ${_fmtDuration(it.durationMinutes)}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTokens.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (it.distanceKm != null)
                        Text(
                          '+${it.distanceKm} km',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.available,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s2),
          ],
      ],
    );
  }
}

class _HistoryMiniKpi extends StatelessWidget {
  const _HistoryMiniKpi({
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
        color: AppTokens.surface,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(color: AppTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppTokens.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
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

class _ActiveTripTimerBanner extends StatelessWidget {
  const _ActiveTripTimerBanner({required this.trip});

  final ActiveTripRecord trip;

  @override
  Widget build(BuildContext context) {
    final elapsed = formatElapsedTripDuration(trip.startedAt);
    return Container(
      padding: const EdgeInsets.all(AppTokens.s3),
      decoration: BoxDecoration(
        color: AppTokens.primary,
        borderRadius: BorderRadius.circular(AppTokens.rLg),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppTokens.primaryHover,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.directions_car_rounded,
              color: AppTokens.surface,
              size: 20,
            ),
          ),
          const SizedBox(width: AppTokens.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PERJALANAN SEDANG BERJALAN',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.primarySoft,
                    letterSpacing: 0.4,
                  ),
                ),
                Text(
                  '${trip.plateNumber} · ${trip.destination}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppTokens.surface,
                  ),
                ),
                const Text(
                  'Status tetap aktif walau aplikasi ditutup · berhenti saat Check-In pool',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppTokens.primarySoft,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTokens.s2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTokens.surface,
              borderRadius: BorderRadius.circular(AppTokens.rSm),
            ),
            child: Text(
              elapsed,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTokens.primary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderStatChip extends StatelessWidget {
  const _HeaderStatChip({
    required this.label,
    required this.value,
    this.urgent = false,
  });

  final String label;
  final String value;
  final bool urgent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: urgent ? AppTokens.decline : AppTokens.primaryHover,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppTokens.surface,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppTokens.surface,
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingAckHeroCard extends StatelessWidget {
  const _PendingAckHeroCard({
    required this.isEmergency,
    required this.badgeText,
    required this.title,
    required this.subtitle,
    required this.destination,
    required this.scheduleText,
    required this.busy,
    required this.canAppeal,
    required this.onTap,
    required this.onConfirm,
    required this.onAppeal,
  });

  final bool isEmergency;
  final String badgeText;
  final String title;
  final String subtitle;
  final String destination;
  final String scheduleText;
  final bool busy;
  final bool canAppeal;
  final VoidCallback onTap;
  final VoidCallback onConfirm;
  final VoidCallback onAppeal;

  @override
  Widget build(BuildContext context) {
    final accent = isEmergency ? AppTokens.overdue : AppTokens.primary;
    final softBg = isEmergency ? AppTokens.overdueSoft : AppTokens.primarySoft;

    return Container(
      decoration: BoxDecoration(
        color: softBg,
        borderRadius: BorderRadius.circular(AppTokens.rLg),
        border: Border.all(color: accent, width: 1.5),
      ),
      child: Material(
        color: AppTokens.transparent,
        borderRadius: BorderRadius.circular(AppTokens.rLg),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.rLg),
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.s3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeText,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppTokens.surface,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      scheduleText,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textSecondary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: accent,
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s2),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTokens.textSecondary,
                  ),
                ),
                Text(
                  'Tujuan: $destination',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ketuk kartu untuk baca detail & instruksi lengkap',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(height: AppTokens.s2),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: AppTokens.surface,
                        ),
                        onPressed: busy ? null : onConfirm,
                        icon: const Icon(Icons.check_circle_rounded, size: 17),
                        label: Text(
                          busy ? 'Mengonfirmasi...' : 'Konfirmasi Terima',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                    if (canAppeal) ...[
                      const SizedBox(width: AppTokens.s2),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTokens.decline,
                            side: const BorderSide(color: AppTokens.decline),
                            backgroundColor: AppTokens.surface,
                          ),
                          onPressed: busy ? null : onAppeal,
                          icon: const Icon(Icons.gavel_rounded, size: 15),
                          label: const Text('Banding'),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SopFiveStageStepper extends StatelessWidget {
  const _SopFiveStageStepper({required this.wf});

  final SopWorkflowModel wf;

  int get _activeStep {
    if (wf.bookingStatus == 'COMPLETED' || wf.keysReturnedAt != null) return 5;
    if (wf.postCheckinCompletedAt != null) return 4;
    if (wf.gateReturnedAt != null) return 3;
    if (wf.bookingStatus == 'CHECKED_OUT' || wf.gateCheckoutAt != null) return 2;
    if (wf.preCheckoutCompletedAt != null) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    const stages = ['Persiapan', 'Pos Keluar', 'Jalan', 'Pos Masuk', 'Selesai'];
    final current = _activeStep;

    return Row(
      children: [
        for (var i = 0; i < stages.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < current
                        ? AppTokens.available
                        : i == current
                            ? AppTokens.primary
                            : AppTokens.subtle,
                    border: Border.all(
                      color: i < current
                          ? AppTokens.available
                          : i == current
                              ? AppTokens.primary
                              : AppTokens.border,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: i < current
                      ? const Icon(
                          Icons.check_rounded,
                          size: 12,
                          color: AppTokens.surface,
                        )
                      : Text(
                          '${i + 1}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: i == current
                                ? AppTokens.surface
                                : AppTokens.textMuted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                ),
                const SizedBox(height: 3),
                Text(
                  stages[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight:
                        i == current ? FontWeight.w800 : FontWeight.w600,
                    color: i < current
                        ? AppTokens.available
                        : i == current
                            ? AppTokens.primary
                            : AppTokens.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (i < stages.length - 1)
            Container(
              width: 10,
              height: 2,
              margin: const EdgeInsets.only(bottom: 14),
              color: i < current ? AppTokens.available : AppTokens.border,
            ),
        ],
      ],
    );
  }
}

class _FuelBarIndicator extends StatelessWidget {
  const _FuelBarIndicator({required this.fuelPct});

  final double fuelPct;

  @override
  Widget build(BuildContext context) {
    const segments = 8;
    final filled = ((fuelPct.clamp(0, 100) / 100) * segments).round();
    final Color activeColor = fuelPct <= 25
        ? AppTokens.overdue
        : fuelPct <= 50
            ? AppTokens.maintenance
            : AppTokens.available;

    return Row(
      children: [
        const Text(
          'E',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppTokens.overdue,
          ),
        ),
        const SizedBox(width: 6),
        for (var i = 0; i < segments; i++) ...[
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: i < filled ? activeColor : AppTokens.border,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (i < segments - 1) const SizedBox(width: 4),
        ],
        const SizedBox(width: 6),
        const Text(
          'F',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppTokens.available,
          ),
        ),
      ],
    );
  }
}

class _FourSidePhotoGrid extends StatelessWidget {
  const _FourSidePhotoGrid({
    required this.title,
    required this.photos,
    required this.disabled,
    required this.onCapture,
    required this.onRemove,
    this.includeOdometerSlot = false,
  });

  final String title;
  final Map<String, String> photos;
  final bool disabled;
  final Future<void> Function(String slot) onCapture;
  final void Function(String slot) onRemove;
  final bool includeOdometerSlot;

  static const List<(String, String)> _slots4 = [
    ('FRONT', 'Depan (+ Plat)'),
    ('LEFT', 'Samping Kiri'),
    ('BACK', 'Belakang (+ Plat)'),
    ('RIGHT', 'Samping Kanan'),
  ];

  static const List<(String, String)> _slots5 = [
    ('FRONT', 'Depan (+ Plat)'),
    ('LEFT', 'Samping Kiri'),
    ('BACK', 'Belakang (+ Plat)'),
    ('RIGHT', 'Samping Kanan'),
    ('ODOMETER_FUEL', 'Odo & BBM Bar'),
  ];

  @override
  Widget build(BuildContext context) {
    final slots = includeOdometerSlot ? _slots5 : _slots4;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppTokens.textPrimary,
          ),
        ),
        const SizedBox(height: AppTokens.s2),
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.55,
          children: [
            for (final slot in slots) _buildSlot(slot.$1, slot.$2),
          ],
        ),
      ],
    );
  }

  Widget _buildSlot(String key, String label) {
    final raw = photos[key];
    if (raw != null && raw.isNotEmpty) {
      final comma = raw.indexOf(',');
      final bytes = base64Decode(comma >= 0 ? raw.substring(comma + 1) : raw);
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppTokens.rSm),
            child: Image.memory(bytes, fit: BoxFit.cover),
          ),
          Positioned(
            left: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppTokens.tooltipDark,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.surface,
                ),
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: Material(
              color: AppTokens.tooltipDark,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: disabled ? null : () => onRemove(key),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 13,
                    color: AppTokens.surface,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.rSm),
      onTap: disabled ? null : () => onCapture(key),
      child: Container(
        decoration: BoxDecoration(
          color: AppTokens.subtle,
          borderRadius: BorderRadius.circular(AppTokens.rSm),
          border: Border.all(color: AppTokens.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.add_a_photo_outlined,
              size: 20,
              color: AppTokens.primary,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTokens.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
