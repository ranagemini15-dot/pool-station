import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/sop_workflow_models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/services/driver_notification_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import 'driver_appeal_sheet.dart';
import 'driver_task_detail_sheet.dart';

enum _ScheduleEntryKind { pool, assignment, hris }

class _UnifiedScheduleEntry {
  const _UnifiedScheduleEntry({
    required this.kind,
    required this.sortTime,
    this.poolBooking,
    this.assignment,
    this.hris,
  });

  final _ScheduleEntryKind kind;
  final DateTime sortTime;
  final SopWorkflowModel? poolBooking;
  final DriverAssignmentModel? assignment;
  final DriverHrisScheduleModel? hris;
}

class DriverScheduleScreen extends ConsumerStatefulWidget {
  const DriverScheduleScreen({super.key});

  @override
  ConsumerState<DriverScheduleScreen> createState() =>
      _DriverScheduleScreenState();
}

class _DriverScheduleScreenState extends ConsumerState<DriverScheduleScreen> {
  bool _loading = true;
  String? _error;
  DriverUnifiedScheduleModel? _schedule;
  List<DriverJobHistoryItem> _completedHistory = const [];
  String _filter = 'ALL'; // ALL | POOL | ASSIGNMENT | HRIS | DONE
  String? _ackingTaskId;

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
      final schedFuture = api.getDriverUnifiedSchedule();
      final doneFuture = api
          .getDriverJobHistory(status: 'COMPLETED', limit: 40)
          .then((r) => r.items)
          .catchError((_) => <DriverJobHistoryItem>[]);
      final results = await Future.wait<dynamic>([schedFuture, doneFuture]);
      if (!mounted) return;
      setState(() {
        _schedule = results[0] as DriverUnifiedScheduleModel;
        _completedHistory = results[1] as List<DriverJobHistoryItem>;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat jadwal supir: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _acknowledge(String kind, String taskId, String label) async {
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

  String _dayHeaderLabel(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(local.year, local.month, local.day);
    final diff = target.difference(today).inDays;
    final dateText = DateFormat('EEE, dd MMM yyyy').format(local);
    if (diff == 0) return 'Hari Ini · $dateText';
    if (diff == 1) return 'Besok · $dateText';
    if (diff == -1) return 'Kemarin · $dateText';
    return dateText;
  }

  String _fmtRange(DateTime? start, DateTime? end) {
    if (start == null) return '-';
    final s = DateFormat('dd MMM HH:mm').format(start.toLocal());
    if (end == null) return s;
    final e = DateFormat('dd MMM HH:mm').format(end.toLocal());
    return '$s – $e';
  }

  List<_UnifiedScheduleEntry> _buildEntries() {
    final sched = _schedule;
    if (sched == null) return const [];
    final out = <_UnifiedScheduleEntry>[];

    if (_filter == 'ALL' || _filter == 'POOL') {
      for (final b in sched.poolBookings) {
        out.add(_UnifiedScheduleEntry(
          kind: _ScheduleEntryKind.pool,
          sortTime: b.startTime ?? DateTime.now(),
          poolBooking: b,
        ));
      }
    }
    if (_filter == 'ALL' || _filter == 'ASSIGNMENT') {
      for (final a in sched.driverAssignments) {
        out.add(_UnifiedScheduleEntry(
          kind: _ScheduleEntryKind.assignment,
          sortTime: a.startTime ?? DateTime.now(),
          assignment: a,
        ));
      }
    }
    if (_filter == 'ALL' || _filter == 'HRIS') {
      for (final h in sched.hrisSchedules) {
        out.add(_UnifiedScheduleEntry(
          kind: _ScheduleEntryKind.hris,
          sortTime: h.startTime ?? DateTime.now(),
          hris: h,
        ));
      }
    }
    out.sort((a, b) => a.sortTime.compareTo(b.sortTime));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final entries = _buildEntries();
    final sched = _schedule;
    final poolCount = sched?.poolBookings.length ?? 0;
    final asgCount = sched?.driverAssignments.length ?? 0;
    final hrisCount = sched?.hrisSchedules.length ?? 0;

    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          Stack(
            children: [
              Container(height: 52, width: double.infinity, color: AppTokens.primary),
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
                        'Jadwal Lengkap & Banding',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Semua penugasan Pool, Non-Pool Direksi & absensi HRIS dalam satu lini masa.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppTokens.s3),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _FilterPill(
                            label: 'Semua (${poolCount + asgCount + hrisCount})',
                            selected: _filter == 'ALL',
                            onTap: () => setState(() => _filter = 'ALL'),
                          ),
                          _FilterPill(
                            label: 'Mobil Pool ($poolCount)',
                            selected: _filter == 'POOL',
                            onTap: () => setState(() => _filter = 'POOL'),
                          ),
                          _FilterPill(
                            label: 'Direksi ($asgCount)',
                            selected: _filter == 'ASSIGNMENT',
                            onTap: () => setState(() => _filter = 'ASSIGNMENT'),
                          ),
                          _FilterPill(
                            label: 'HRIS ($hrisCount)',
                            selected: _filter == 'HRIS',
                            onTap: () => setState(() => _filter = 'HRIS'),
                          ),
                          _FilterPill(
                            label: 'Selesai (${_completedHistory.length})',
                            selected: _filter == 'DONE',
                            onTap: () => setState(() => _filter = 'DONE'),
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
                else if (_filter == 'DONE') ...[
                  if (_completedHistory.isEmpty)
                    const AppCard(
                      child: Text(
                        'Belum ada pekerjaan supir yang selesai.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (final h in _completedHistory) ...[
                      AppCard(
                        onTap: () => showDriverHistoryDetailSheet(
                          context,
                          item: h,
                          onOpenPdf: h.isPool
                              ? () => context.push(
                                    '/bookings/${h.taskId}/document?type=SURAT_JALAN',
                                  )
                              : null,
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
                                    color: AppTokens.availableSoft,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    h.isPool ? 'POOL · SELESAI' : 'NON-POOL · SELESAI',
                                    style: const TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: AppTokens.available,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  h.taskCode,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: AppTokens.textMuted,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 16,
                                  color: AppTokens.textMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              h.vehicleLabel,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                            Text(
                              '${h.requesterName} → ${h.destination}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTokens.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_fmtRange(h.actualStartAt ?? h.startTime, h.actualEndAt ?? h.endTime)}'
                              '${h.distanceKm != null ? " · +${h.distanceKm} km" : ""}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTokens.textMuted,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppTokens.s2),
                    ],
                ]
                else if (entries.isEmpty)
                  const AppCard(
                    child: Text(
                      'Tidak ada jadwal pada rentang ini. Tarik ke bawah untuk menyegarkan.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  )
                else
                  ..._buildGroupedWidgets(entries),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGroupedWidgets(List<_UnifiedScheduleEntry> entries) {
    final widgets = <Widget>[];
    String? lastDayKey;

    for (final entry in entries) {
      final local = entry.sortTime.toLocal();
      final dayKey = '${local.year}-${local.month}-${local.day}';
      if (dayKey != lastDayKey) {
        lastDayKey = dayKey;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: AppTokens.s2, bottom: AppTokens.s2),
            child: Text(
              _dayHeaderLabel(local),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppTokens.textSecondary,
              ),
            ),
          ),
        );
      }

      switch (entry.kind) {
        case _ScheduleEntryKind.pool:
          widgets.add(_buildPoolCard(entry.poolBooking!));
        case _ScheduleEntryKind.assignment:
          widgets.add(_buildAssignmentCard(entry.assignment!));
        case _ScheduleEntryKind.hris:
          widgets.add(_buildHrisCard(entry.hris!));
      }
      widgets.add(const SizedBox(height: AppTokens.s2));
    }
    return widgets;
  }

  Widget _buildPoolCard(SopWorkflowModel wf) {
    final busy = _ackingTaskId == wf.bookingId;
    return AppCard(
      onTap: () => showPoolTaskDetailSheet(
        context,
        wf: wf,
        onConfirm: wf.needsDriverAck && !busy
            ? () => _acknowledge('pool', wf.bookingId, wf.bookingCode)
            : null,
        onAppeal: wf.needsDriverAck && wf.canAppeal && !busy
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
                        'Banding berhasil dikirim ke Admin GA.',
                      ),
                    ),
                  );
                  await _load();
                }
              }
            : null,
        onPreCheckout: wf.isReadyToStartTask
            ? () => context.go('/driver/tasks')
            : null,
        onOpenPdf: () => context.push(
          '/bookings/${wf.bookingId}/document?type=SURAT_JALAN',
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: wf.isEmergency
                      ? AppTokens.overdueSoft
                      : AppTokens.primarySoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  wf.isEmergency ? 'DARURAT · MOBIL POOL' : 'MOBIL POOL',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: wf.isEmergency
                        ? AppTokens.overdue
                        : AppTokens.primary,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: driverAckBackground(wf.driverAckStatus),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  wf.isDriverConfirmed && wf.bookingStatus == 'APPROVED'
                      ? 'TERJADWALKAN · TERKUNCI'
                      : driverAckLabel(wf.driverAckStatus),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: driverAckForeground(wf.driverAckStatus),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: AppTokens.textMuted,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s2),
          Text(
            '${wf.plateNumber} — ${wf.vehicleName}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppTokens.textPrimary,
            ),
          ),
          Text(
            '${wf.bookingCode} · ${wf.requesterName} → ${wf.destination}',
            style: const TextStyle(
              fontSize: 12,
              color: AppTokens.textSecondary,
            ),
          ),
          Text(
            _fmtRange(wf.startTime, wf.endTime),
            style: const TextStyle(
              fontSize: 11,
              color: AppTokens.textMuted,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (wf.isDriverAppealed && wf.driverAppealReason != null) ...[
            const SizedBox(height: AppTokens.s2),
            Container(
              padding: const EdgeInsets.all(AppTokens.s2),
              decoration: BoxDecoration(
                color: AppTokens.maintenanceSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                'Alasan banding: ${wf.driverAppealReason}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTokens.textPrimary,
                ),
              ),
            ),
          ],
          if (wf.isReadyToStartTask || wf.isOnTrip) ...[
            const SizedBox(height: AppTokens.s2),
            FilledButton.tonalIcon(
              onPressed: () => context.go('/driver/tasks'),
              icon: Icon(
                wf.isOnTrip
                    ? Icons.timer_rounded
                    : Icons.play_arrow_rounded,
                size: 16,
              ),
              label: Text(
                wf.isOnTrip
                    ? 'Lihat Perjalanan & Timer Aktif'
                    : 'Hari-H Tiba — Buka Mulai Tugas',
              ),
            ),
          ],
          if (wf.needsDriverAck || wf.canAppeal) ...[
            const SizedBox(height: AppTokens.s2),
            Row(
              children: [
                if (wf.needsDriverAck)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => _acknowledge('pool', wf.bookingId, wf.bookingCode),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: Text(busy ? 'Memproses...' : 'Konfirmasi'),
                    ),
                  ),
                if (wf.needsDriverAck && wf.canAppeal)
                  const SizedBox(width: AppTokens.s2),
                if (wf.canAppeal)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () async {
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
                                      'Banding berhasil dikirim ke Admin GA.',
                                    ),
                                  ),
                                );
                                await _load();
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTokens.decline,
                        side: const BorderSide(color: AppTokens.decline),
                      ),
                      icon: const Icon(Icons.gavel_rounded, size: 15),
                      label: Text(wf.isDriverAppealed ? 'Ubah Banding' : 'Banding'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAssignmentCard(DriverAssignmentModel da) {
    final busy = _ackingTaskId == da.id;
    return AppCard(
      onTap: () => showDriverAssignmentDetailSheet(
        context,
        assignment: da,
        onConfirm: da.needsDriverAck && !busy
            ? () => _acknowledge('assignment', da.id, da.assignmentCode)
            : null,
        onAppeal: da.needsDriverAck && da.canAppeal && !busy
            ? () async {
                final ok = await showDriverAppealSheet(
                  context: context,
                  ref: ref,
                  taskKind: 'assignment',
                  taskId: da.id,
                  taskTitle: da.assignmentCode,
                  taskSubtitle: '${da.requesterName} · ${da.destination}',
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
        onStart: da.isReadyToStartTask
            ? () => context.go('/driver/tasks')
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTokens.bookedSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'NON-POOL DIREKSI',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.booked,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: driverAckBackground(da.driverAckStatus),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  da.isDriverConfirmed && da.isScheduled
                      ? 'TERJADWALKAN · TERKUNCI'
                      : driverAckLabel(da.driverAckStatus),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: driverAckForeground(da.driverAckStatus),
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: AppTokens.textMuted,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s2),
          Text(
            '${da.requesterName} · ${da.vehicleNote}',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppTokens.textPrimary,
            ),
          ),
          Text(
            '${da.assignmentCode} → ${da.destination}',
            style: const TextStyle(
              fontSize: 12,
              color: AppTokens.textSecondary,
            ),
          ),
          Text(
            _fmtRange(da.startTime, da.endTime),
            style: const TextStyle(
              fontSize: 11,
              color: AppTokens.textMuted,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (da.isDriverAppealed && da.driverAppealReason != null) ...[
            const SizedBox(height: AppTokens.s2),
            Container(
              padding: const EdgeInsets.all(AppTokens.s2),
              decoration: BoxDecoration(
                color: AppTokens.maintenanceSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                'Alasan banding: ${da.driverAppealReason}',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTokens.textPrimary,
                ),
              ),
            ),
          ],
          if (da.isReadyToStartTask || da.isInProgress) ...[
            const SizedBox(height: AppTokens.s2),
            FilledButton.tonalIcon(
              onPressed: () => context.go('/driver/tasks'),
              icon: Icon(
                da.isInProgress
                    ? Icons.timer_rounded
                    : Icons.play_arrow_rounded,
                size: 16,
              ),
              label: Text(
                da.isInProgress
                    ? 'Lihat Perjalanan & Timer Aktif'
                    : 'Hari-H Tiba — Buka Mulai Tugas',
              ),
            ),
          ],
          if (da.needsDriverAck || da.canAppeal) ...[
            const SizedBox(height: AppTokens.s2),
            Row(
              children: [
                if (da.needsDriverAck)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => _acknowledge(
                                'assignment',
                                da.id,
                                da.assignmentCode,
                              ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: Text(busy ? 'Memproses...' : 'Konfirmasi'),
                    ),
                  ),
                if (da.needsDriverAck && da.canAppeal)
                  const SizedBox(width: AppTokens.s2),
                if (da.canAppeal)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () async {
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
                                      'Banding penugasan dikirim ke Admin GA.',
                                    ),
                                  ),
                                );
                                await _load();
                              }
                            },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTokens.decline,
                        side: const BorderSide(color: AppTokens.decline),
                      ),
                      icon: const Icon(Icons.gavel_rounded, size: 15),
                      label: Text(da.isDriverAppealed ? 'Ubah Banding' : 'Banding'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildHrisCard(DriverHrisScheduleModel hs) {
    final isAbsence = hs.scheduleType == 'LEAVE' ||
        hs.scheduleType == 'SICK' ||
        hs.scheduleType == 'PERMIT';
    final isOff = hs.scheduleType == 'OFF';
    final fg = isAbsence
        ? AppTokens.overdue
        : isOff
            ? AppTokens.outOfService
            : AppTokens.available;
    final bg = isAbsence
        ? AppTokens.overdueSoft
        : isOff
            ? AppTokens.outOfServiceSoft
            : AppTokens.availableSoft;

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s3,
        vertical: AppTokens.s2,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(
              isAbsence
                  ? Icons.event_busy_rounded
                  : isOff
                      ? Icons.weekend_outlined
                      : Icons.badge_outlined,
              size: 18,
              color: fg,
            ),
          ),
          const SizedBox(width: AppTokens.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HRIS · ${hs.scheduleType}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                Text(
                  hs.notes?.isNotEmpty == true ? hs.notes! : 'Jadwal reguler',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTokens.textSecondary,
                  ),
                ),
                Text(
                  _fmtRange(hs.startTime, hs.endTime),
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppTokens.textMuted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: selected ? AppTokens.primary : AppTokens.textSecondary,
        ),
      ),
      selected: selected,
      selectedColor: AppTokens.primarySoft,
      backgroundColor: AppTokens.subtle,
      side: BorderSide(
        color: selected ? AppTokens.primary : AppTokens.border,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
