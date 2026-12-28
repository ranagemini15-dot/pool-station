import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/models/sop_workflow_models.dart';
import '../../core/services/active_trip_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_status_chip.dart';
import 'driver_appeal_sheet.dart';

String _fmtFullDateTime(DateTime? dt) {
  if (dt == null) return '-';
  return DateFormat('EEE, dd MMM yyyy · HH:mm').format(dt.toLocal());
}

String _fmtScheduleDuration(DateTime? start, DateTime? end) {
  if (start == null || end == null) return '-';
  final diff = end.difference(start);
  if (diff.inMinutes <= 0) return '-';
  final days = diff.inDays;
  final hours = diff.inHours % 24;
  final mins = diff.inMinutes % 60;
  final parts = <String>[];
  if (days > 0) parts.add('$days hari');
  if (hours > 0) parts.add('$hours jam');
  if (mins > 0) parts.add('$mins mnt');
  return parts.join(' ');
}

String _fmtDurationMinutes(int? mins) {
  if (mins == null || mins <= 0) return '-';
  final days = mins ~/ 1440;
  final hours = (mins % 1440) ~/ 60;
  final rem = mins % 60;
  if (days > 0) return '${days}h ${hours}j ${rem}m';
  if (hours > 0) return '${hours}j ${rem}m';
  return '$rem mnt';
}

String _fmtCurrency(double? value) {
  if (value == null) return '-';
  return NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  ).format(value);
}

String _fmtKm(int? value) {
  if (value == null) return '-';
  return '${NumberFormat.decimalPattern('id_ID').format(value)} km';
}

String _tripPurposeLabel(String raw) {
  switch (raw.toUpperCase()) {
    case 'OPERASIONAL':
      return 'Operasional / Dinas';
    case 'DINAS_LUAR_KOTA':
      return 'Dinas Luar Kota';
    case 'PRIBADI':
      return 'Pribadi (Disetujui)';
    case 'EVENT':
      return 'Event / Tamu Perusahaan';
    default:
      return raw.isEmpty ? '-' : raw;
  }
}

String _assignmentTypeLabel(String raw) {
  switch (raw.toUpperCase()) {
    case 'STANDBY_EVENT':
      return 'Standby Event';
    case 'DRIVER_ONLY':
      return 'Supir Saja · Non-Pool';
    default:
      return raw;
  }
}

String _keyCustodyLabel(String raw) {
  switch (raw.toUpperCase()) {
    case 'SECURITY_POST':
      return 'Pos Security';
    case 'GA_OFFICE':
      return 'Ruang Admin GA';
    case 'KEY_BOX':
      return 'Key Box Pool';
    default:
      return raw;
  }
}

Future<void> showPoolTaskDetailSheet(
  BuildContext context, {
  required SopWorkflowModel wf,
  ActiveTripRecord? activeTrip,
  VoidCallback? onConfirm,
  VoidCallback? onAppeal,
  VoidCallback? onPreCheckout,
  VoidCallback? onShowLargeQr,
  VoidCallback? onPostCheckin,
  VoidCallback? onAddExpense,
  VoidCallback? onOpenPdf,
}) {
  final hasNotes = (wf.notes ?? '').trim().isNotEmpty;
  final hasOverride = (wf.overrideReason ?? '').trim().isNotEmpty;
  final hasAppeal = wf.isDriverAppealed &&
      (wf.driverAppealReason ?? '').trim().isNotEmpty;
  final hasAnyProgress = wf.preCheckoutCompletedAt != null ||
      wf.gateCheckoutAt != null ||
      wf.gateReturnedAt != null ||
      wf.postCheckinCompletedAt != null ||
      wf.keysReturnedAt != null;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
    ),
    builder: (ctx) {
      void runAfterClose(VoidCallback cb) {
        Navigator.of(ctx).pop();
        cb();
      }

      return _TaskDetailSheetShell(
        badgeText: wf.isEmergency ? 'DARURAT · BREAK-GLASS' : 'MOBIL POOL',
        badgeBg:
            wf.isEmergency ? AppTokens.overdueSoft : AppTokens.primarySoft,
        badgeFg: wf.isEmergency ? AppTokens.overdue : AppTokens.primary,
        codeText: wf.bookingCode,
        title: '${wf.plateNumber} — ${wf.vehicleName}',
        subtitle: wf.destination,
        statusChip: AppStatusChip(
          status: wf.isScheduledLocked
              ? 'SCHEDULED'
              : wf.isReadyToStartTask
                  ? 'APPROVED'
                  : wf.bookingStatus,
        ),
        ackText: wf.isDriverConfirmed && wf.bookingStatus == 'APPROVED'
            ? 'TERJADWALKAN · TERKUNCI'
            : driverAckLabel(wf.driverAckStatus),
        ackBg: driverAckBackground(wf.driverAckStatus),
        ackFg: driverAckForeground(wf.driverAckStatus),
        bodyChildren: [
          if ((wf.readyForGate || wf.isOnTrip) && onShowLargeQr != null)
            _GatePassDetailCard(
              code: wf.gatePassQr ?? 'GP-${wf.bookingCode}',
              qrBytes: wf.qrImageBytes,
              gateCheckoutAt: wf.gateCheckoutAt,
              onOpenQr: () => runAfterClose(onShowLargeQr),
            ),
          if (wf.isOnTrip && (activeTrip != null || wf.gateCheckoutAt != null))
            _HighlightBox(
              icon: Icons.timer_rounded,
              title: 'Perjalanan Sedang Berjalan',
              body:
                  'Durasi aktif: ${formatElapsedTripDuration(activeTrip?.startedAt ?? wf.gateCheckoutAt!)} — berhenti otomatis saat Check-In di Pos Security.',
              bg: AppTokens.availableSoft,
              fg: AppTokens.available,
              borderColor: AppTokens.available.withValues(alpha: 0.35),
            ),
          if (hasNotes)
            _HighlightBox(
              icon: Icons.sticky_note_2_outlined,
              title: 'Instruksi / Catatan Admin & Pemohon',
              body: wf.notes!.trim(),
              bg: AppTokens.primarySoft,
              fg: AppTokens.primary,
              borderColor: AppTokens.primary.withValues(alpha: 0.25),
            ),
          if (hasOverride)
            _HighlightBox(
              icon: Icons.flash_on_rounded,
              title: 'Alasan Override / Darurat',
              body: wf.overrideReason!.trim(),
              bg: AppTokens.overdueSoft,
              fg: AppTokens.overdue,
              borderColor: AppTokens.overdue.withValues(alpha: 0.3),
            ),
          if (hasAppeal)
            _HighlightBox(
              icon: Icons.gavel_rounded,
              title:
                  'Banding Diajukan${wf.driverAppealCategory != null ? " (${wf.driverAppealCategory})" : ""}',
              body: wf.driverAppealReason!.trim(),
              bg: AppTokens.maintenanceSoft,
              fg: AppTokens.maintenance,
              borderColor: AppTokens.maintenance.withValues(alpha: 0.3),
            ),
          _DetailSection(
            title: 'Detail Penugasan',
            rows: [
              _DetailRow(label: 'Pemohon / Pejabat', value: wf.requesterName),
              _DetailRow(label: 'Departemen', value: wf.requesterDepartment),
              if ((wf.requesterPhone ?? '').isNotEmpty)
                _DetailRow(
                  label: 'No. HP Pemohon',
                  value: wf.requesterPhone!,
                  tabular: true,
                  copyable: true,
                ),
              _DetailRow(label: 'Tujuan Lengkap', value: wf.destination),
              _DetailRow(
                label: 'Keperluan',
                value:
                    '${_tripPurposeLabel(wf.tripPurpose)}${wf.isOutOfTown ? " · Luar Kota" : " · Dalam Kota"}',
              ),
              _DetailRow(
                label: 'Jumlah Penumpang',
                value: '${wf.passengerCount} orang',
                tabular: true,
              ),
              if ((wf.pickupPoolName ?? '').isNotEmpty)
                _DetailRow(label: 'Pool Jemput', value: wf.pickupPoolName!),
              if ((wf.returnPoolName ?? '').isNotEmpty)
                _DetailRow(label: 'Pool Kembali', value: wf.returnPoolName!),
              _DetailRow(
                label: 'Jadwal Berangkat',
                value: _fmtFullDateTime(wf.startTime),
                tabular: true,
              ),
              _DetailRow(
                label: 'Jadwal Selesai',
                value: _fmtFullDateTime(wf.endTime),
                tabular: true,
              ),
              _DetailRow(
                label: 'Estimasi Durasi',
                value: _fmtScheduleDuration(wf.startTime, wf.endTime),
                tabular: true,
              ),
            ],
          ),
          _DetailSection(
            title: 'Detail Kendaraan & SOP',
            rows: [
              _DetailRow(label: 'Plat Nomor', value: wf.plateNumber),
              _DetailRow(label: 'Unit Kendaraan', value: wf.vehicleName),
              _DetailRow(label: 'Kategori', value: wf.vehicleCategory),
              _DetailRow(
                label: 'Odometer Terakhir',
                value: _fmtKm(wf.lastOdometerKm),
                tabular: true,
              ),
              _DetailRow(
                label: 'Lokasi Kunci',
                value: _keyCustodyLabel(wf.keyCustodyLocation),
              ),
              _DetailRow(
                label: 'Batas Serah Kunci',
                value: '${wf.keyReturnTimeoutMinutes} menit setelah tiba',
                tabular: true,
              ),
              _DetailRow(
                label: 'Pelacakan GPS',
                value: wf.requiresGpsTracking
                    ? 'Wajib Aktif Selama Perjalanan'
                    : 'Opsional',
              ),
              if (wf.preCheckoutGraceMinutes > 0 && !wf.isEmergency)
                _DetailRow(
                  label: 'Jendela Ceklist Awal',
                  value: 'H-${wf.preCheckoutGraceMinutes} menit',
                  tabular: true,
                ),
            ],
          ),
          if (hasAnyProgress)
            _DetailSection(
              title: 'Progres & Catatan Aktual',
              rows: [
                if (wf.preCheckoutCompletedAt != null)
                  _DetailRow(
                    label: 'Pre-Check-Out',
                    value:
                        '${_fmtFullDateTime(wf.preCheckoutCompletedAt)}'
                        '${wf.preCheckoutOdometerKm != null ? "\nOdo: ${_fmtKm(wf.preCheckoutOdometerKm)}" : ""}'
                        '${wf.preCheckoutFuelPct != null ? " · BBM: ${wf.preCheckoutFuelPct}%" : ""}'
                        '${wf.preCheckoutEtollBalance != null ? " · E-Toll: ${_fmtCurrency(wf.preCheckoutEtollBalance)}" : ""}',
                    tabular: true,
                  ),
                if (wf.gateCheckoutAt != null)
                  _DetailRow(
                    label: 'Keluar Gerbang',
                    value: _fmtFullDateTime(wf.gateCheckoutAt),
                    tabular: true,
                  ),
                if (wf.gateReturnedAt != null)
                  _DetailRow(
                    label: 'Masuk Gerbang',
                    value: _fmtFullDateTime(wf.gateReturnedAt),
                    tabular: true,
                  ),
                if (wf.postCheckinCompletedAt != null)
                  _DetailRow(
                    label: 'Post-Check-In',
                    value:
                        '${_fmtFullDateTime(wf.postCheckinCompletedAt)}'
                        '${wf.postCheckinOdometerKm != null ? "\nOdo: ${_fmtKm(wf.postCheckinOdometerKm)}" : ""}'
                        '${wf.postCheckinEtollBalance != null ? " · E-Toll: ${_fmtCurrency(wf.postCheckinEtollBalance)}" : ""}',
                    tabular: true,
                  ),
                if (wf.keysReturnedAt != null)
                  _DetailRow(
                    label: 'Serah Kunci Fisik',
                    value: _fmtFullDateTime(wf.keysReturnedAt),
                    tabular: true,
                  ),
              ],
            ),
        ],
        footerActions: [
          if (wf.needsDriverAck && onConfirm != null)
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => runAfterClose(onConfirm),
                icon: const Icon(Icons.check_circle_rounded, size: 17),
                label: const Text('Konfirmasi Terima'),
              ),
            ),
          if (wf.needsDriverAck && wf.canAppeal && onAppeal != null)
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTokens.decline,
                  side: const BorderSide(color: AppTokens.decline),
                ),
                onPressed: () => runAfterClose(onAppeal),
                icon: const Icon(Icons.gavel_rounded, size: 15),
                label: const Text('Banding'),
              ),
            ),
          if (!wf.needsDriverAck && wf.isReadyToStartTask && onPreCheckout != null)
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => runAfterClose(onPreCheckout),
                icon: Icon(
                  wf.isEmergency
                      ? Icons.flash_on_rounded
                      : Icons.play_arrow_rounded,
                  size: 17,
                ),
                label: Text(wf.isEmergency ? 'Mulai Darurat' : 'Mulai Tugas'),
              ),
            ),
          if (wf.readyForGate && onShowLargeQr != null)
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => runAfterClose(onShowLargeQr),
                icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                label: const Text('Perbesar QR'),
              ),
            ),
          if (wf.canStartPostCheckin && onPostCheckin != null)
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => runAfterClose(onPostCheckin),
                icon: const Icon(Icons.fact_check_rounded, size: 17),
                label: const Text('Inspeksi Akhir'),
              ),
            ),
          if (wf.canStartPostCheckin && onAddExpense != null)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => runAfterClose(onAddExpense),
                icon: const Icon(Icons.local_gas_station_rounded, size: 15),
                label: const Text('BBM/Tol'),
              ),
            ),
          if (onOpenPdf != null && !wf.needsDriverAck)
            OutlinedButton.icon(
              onPressed: () => runAfterClose(onOpenPdf),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 15),
              label: const Text('Surat Jalan'),
            ),
        ],
      );
    },
  );
}

Future<void> showDriverAssignmentDetailSheet(
  BuildContext context, {
  required DriverAssignmentModel assignment,
  ActiveTripRecord? activeTrip,
  VoidCallback? onConfirm,
  VoidCallback? onAppeal,
  VoidCallback? onStart,
  VoidCallback? onComplete,
  VoidCallback? onShowQr,
}) {
  final hasNotes = (assignment.notes ?? '').trim().isNotEmpty;
  final hasAppeal = assignment.isDriverAppealed &&
      (assignment.driverAppealReason ?? '').trim().isNotEmpty;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
    ),
    builder: (ctx) {
      void runAfterClose(VoidCallback cb) {
        Navigator.of(ctx).pop();
        cb();
      }

      return _TaskDetailSheetShell(
        badgeText: _assignmentTypeLabel(assignment.assignmentType).toUpperCase(),
        badgeBg: AppTokens.bookedSoft,
        badgeFg: AppTokens.booked,
        codeText: assignment.assignmentCode,
        title: assignment.requesterName,
        subtitle: assignment.destination,
        statusChip: AppStatusChip(
          status: assignment.isInProgress
              ? 'IN_USE'
              : assignment.isScheduledLocked
                  ? 'SCHEDULED'
                  : assignment.needsDriverAck
                      ? 'PENDING'
                      : 'BOOKED',
        ),
        ackText: assignment.isDriverConfirmed && assignment.isScheduled
            ? 'TERJADWALKAN · TERKUNCI'
            : driverAckLabel(assignment.driverAckStatus),
        ackBg: driverAckBackground(assignment.driverAckStatus),
        ackFg: driverAckForeground(assignment.driverAckStatus),
        bodyChildren: [
          if (assignment.isInProgress && onShowQr != null)
            _GatePassDetailCard(
              code: assignment.gatePassQr ?? 'GP-${assignment.assignmentCode}',
              qrBytes: assignment.qrImageBytes,
              gateCheckoutAt: assignment.gateCheckoutAt,
              gateCheckoutByName: assignment.gateCheckoutByName,
              onOpenQr: () => runAfterClose(onShowQr),
            ),
          if (assignment.isInProgress && activeTrip != null)
            _HighlightBox(
              icon: Icons.timer_rounded,
              title: 'Tugas Sedang Berjalan',
              body:
                  'Durasi aktif: ${formatElapsedTripDuration(activeTrip.startedAt)} — berhenti saat Anda menekan Check-In / Selesai Tugas.',
              bg: AppTokens.availableSoft,
              fg: AppTokens.available,
              borderColor: AppTokens.available.withValues(alpha: 0.35),
            ),
          if (hasNotes)
            _HighlightBox(
              icon: Icons.sticky_note_2_outlined,
              title: 'Instruksi / Catatan Admin',
              body: assignment.notes!.trim(),
              bg: AppTokens.primarySoft,
              fg: AppTokens.primary,
              borderColor: AppTokens.primary.withValues(alpha: 0.25),
            ),
          if (hasAppeal)
            _HighlightBox(
              icon: Icons.gavel_rounded,
              title:
                  'Banding Diajukan${assignment.driverAppealCategory != null ? " (${assignment.driverAppealCategory})" : ""}',
              body: assignment.driverAppealReason!.trim(),
              bg: AppTokens.maintenanceSoft,
              fg: AppTokens.maintenance,
              borderColor: AppTokens.maintenance.withValues(alpha: 0.3),
            ),
          _DetailSection(
            title: 'Detail Penugasan',
            rows: [
              _DetailRow(
                label: 'Pejabat / Pemohon',
                value: assignment.requesterName,
              ),
              if ((assignment.requesterDepartment ?? '').isNotEmpty)
                _DetailRow(
                  label: 'Departemen',
                  value: assignment.requesterDepartment!,
                ),
              if ((assignment.requesterPhone ?? '').isNotEmpty)
                _DetailRow(
                  label: 'No. HP Pemohon',
                  value: assignment.requesterPhone!,
                  tabular: true,
                  copyable: true,
                ),
              if ((assignment.assignedByName ?? '').isNotEmpty)
                _DetailRow(
                  label: 'Ditugaskan Oleh',
                  value: assignment.assignedByName!,
                ),
              _DetailRow(
                label: 'Tipe Penugasan',
                value: _assignmentTypeLabel(assignment.assignmentType),
              ),
              _DetailRow(
                label: 'Keperluan',
                value: _tripPurposeLabel(assignment.tripPurpose ?? 'OPERASIONAL'),
              ),
              _DetailRow(label: 'Kendaraan', value: assignment.vehicleNote),
              _DetailRow(
                label: 'Tujuan Lengkap',
                value: assignment.destination,
              ),
              _DetailRow(
                label: 'Jadwal Berangkat',
                value: _fmtFullDateTime(assignment.startTime),
                tabular: true,
              ),
              _DetailRow(
                label: 'Jadwal Selesai',
                value: _fmtFullDateTime(assignment.endTime),
                tabular: true,
              ),
              _DetailRow(
                label: 'Estimasi Durasi',
                value: _fmtScheduleDuration(
                  assignment.startTime,
                  assignment.endTime,
                ),
                tabular: true,
              ),
            ],
          ),
        ],
        footerActions: [
          if (assignment.needsDriverAck && onConfirm != null)
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => runAfterClose(onConfirm),
                icon: const Icon(Icons.check_circle_rounded, size: 17),
                label: const Text('Konfirmasi Terima'),
              ),
            ),
          if (assignment.needsDriverAck &&
              assignment.canAppeal &&
              onAppeal != null)
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTokens.decline,
                  side: const BorderSide(color: AppTokens.decline),
                ),
                onPressed: () => runAfterClose(onAppeal),
                icon: const Icon(Icons.gavel_rounded, size: 15),
                label: const Text('Banding'),
              ),
            ),
          if (!assignment.needsDriverAck &&
              assignment.isReadyToStartTask &&
              onStart != null)
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => runAfterClose(onStart),
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('Mulai Tugas'),
              ),
            ),
          if (assignment.isInProgress && onShowQr != null)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => runAfterClose(onShowQr),
                icon: const Icon(Icons.qr_code_2_rounded, size: 17),
                label: const Text('QR Security'),
              ),
            ),
          if (assignment.isInProgress && onComplete != null)
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTokens.available,
                  foregroundColor: AppTokens.surface,
                ),
                onPressed: () => runAfterClose(onComplete),
                icon: const Icon(Icons.check_circle_rounded, size: 17),
                label: const Text('Selesai Tugas'),
              ),
            ),
        ],
      );
    },
  );
}

Future<void> showDriverHistoryDetailSheet(
  BuildContext context, {
  required DriverJobHistoryItem item,
  VoidCallback? onOpenPdf,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
    ),
    builder: (ctx) {
      void runAfterClose(VoidCallback cb) {
        Navigator.of(ctx).pop();
        cb();
      }

      return _TaskDetailSheetShell(
        badgeText: item.isPool ? 'MOBIL POOL · RIWAYAT' : 'NON-POOL · RIWAYAT',
        badgeBg:
            item.isCompleted ? AppTokens.availableSoft : AppTokens.overdueSoft,
        badgeFg: item.isCompleted ? AppTokens.available : AppTokens.overdue,
        codeText: item.taskCode,
        title: item.vehicleLabel,
        subtitle: '${item.requesterName} → ${item.destination}',
        statusChip: AppStatusChip(status: item.status),
        bodyChildren: [
          _DetailSection(
            title: 'Ringkasan Pekerjaan',
            rows: [
              _DetailRow(label: 'Kode Tugas', value: item.taskCode, tabular: true),
              _DetailRow(label: 'Supir', value: item.driverName),
              _DetailRow(
                label: 'Pemohon / Pejabat',
                value: item.requesterName,
              ),
              _DetailRow(label: 'Kendaraan', value: item.vehicleLabel),
              _DetailRow(label: 'Tujuan', value: item.destination),
              _DetailRow(
                label: 'Jadwal',
                value:
                    '${_fmtFullDateTime(item.startTime)}\ns/d ${_fmtFullDateTime(item.endTime)}',
                tabular: true,
              ),
              if (item.actualStartAt != null || item.actualEndAt != null)
                _DetailRow(
                  label: 'Waktu Aktual',
                  value:
                      '${_fmtFullDateTime(item.actualStartAt)}\ns/d ${_fmtFullDateTime(item.actualEndAt)}',
                  tabular: true,
                ),
              _DetailRow(
                label: 'Durasi Tugas',
                value: _fmtDurationMinutes(item.durationMinutes),
                tabular: true,
              ),
              if (item.distanceKm != null)
                _DetailRow(
                  label: 'Jarak Tempuh',
                  value:
                      '+${_fmtKm(item.distanceKm)} (${_fmtKm(item.startOdometerKm)} → ${_fmtKm(item.endOdometerKm)})',
                  tabular: true,
                ),
              if (item.completedAt != null)
                _DetailRow(
                  label: 'Selesai Tercatat',
                  value: _fmtFullDateTime(item.completedAt),
                  tabular: true,
                ),
            ],
          ),
        ],
        footerActions: [
          if (item.isPool && onOpenPdf != null)
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => runAfterClose(onOpenPdf),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                label: const Text('Buka Surat Jalan'),
              ),
            ),
        ],
      );
    },
  );
}

class _TaskDetailSheetShell extends StatelessWidget {
  const _TaskDetailSheetShell({
    required this.badgeText,
    required this.badgeBg,
    required this.badgeFg,
    required this.codeText,
    required this.title,
    required this.subtitle,
    required this.statusChip,
    required this.bodyChildren,
    this.ackText,
    this.ackBg,
    this.ackFg,
    this.footerActions = const [],
  });

  final String badgeText;
  final Color badgeBg;
  final Color badgeFg;
  final String codeText;
  final String title;
  final String subtitle;
  final Widget statusChip;
  final String? ackText;
  final Color? ackBg;
  final Color? ackFg;
  final List<Widget> bodyChildren;
  final List<Widget> footerActions;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (ctx, scrollController) {
        return Column(
          children: [
            const SizedBox(height: AppTokens.s2),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppTokens.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                AppTokens.s3,
                AppTokens.s2,
                AppTokens.s3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                badgeText,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: badgeFg,
                                ),
                              ),
                            ),
                            statusChip,
                            if (ackText != null &&
                                ackBg != null &&
                                ackFg != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: ackBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  ackText!,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: ackFg,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup detail',
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppTokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    codeText,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.textMuted,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTokens.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.all(AppTokens.s4),
                children: [
                  for (var i = 0; i < bodyChildren.length; i++) ...[
                    bodyChildren[i],
                    if (i < bodyChildren.length - 1)
                      const SizedBox(height: AppTokens.s3),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s3,
                  AppTokens.s4,
                  AppTokens.s3,
                ),
                child: Row(
                  children: [
                    if (footerActions.isEmpty)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Tutup'),
                        ),
                      )
                    else ...[
                      for (var i = 0; i < footerActions.length; i++) ...[
                        footerActions[i],
                        if (i < footerActions.length - 1)
                          const SizedBox(width: AppTokens.s2),
                      ],
                      const SizedBox(width: AppTokens.s2),
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Tutup'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _HighlightBox extends StatelessWidget {
  const _HighlightBox({
    required this.icon,
    required this.title,
    required this.body,
    required this.bg,
    required this.fg,
    required this.borderColor,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color bg;
  final Color fg;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.s3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: AppTokens.s2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppTokens.textPrimary,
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

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.rows});

  final String title;
  final List<_DetailRow> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.s3),
      decoration: BoxDecoration(
        color: AppTokens.subtle,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(color: AppTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: AppTokens.textPrimary,
            ),
          ),
          const SizedBox(height: AppTokens.s2),
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1) const Divider(height: 14),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.tabular = false,
    this.copyable = false,
  });

  final String label;
  final String value;
  final bool tabular;
  final bool copyable;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 122,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTokens.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppTokens.s2),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTokens.textPrimary,
              height: 1.35,
              fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
            ),
          ),
        ),
        if (copyable)
          InkWell(
            borderRadius: BorderRadius.circular(AppTokens.rSm),
            onTap: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  duration: Duration(seconds: 2),
                  content: Text('Nomor HP disalin ke clipboard.'),
                ),
              );
            },
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                Icons.copy_rounded,
                size: 16,
                color: AppTokens.primary,
              ),
            ),
          ),
      ],
    );
  }
}

class _GatePassDetailCard extends StatelessWidget {
  const _GatePassDetailCard({
    required this.code,
    required this.onOpenQr,
    this.qrBytes,
    this.gateCheckoutAt,
    this.gateCheckoutByName,
  });

  final String code;
  final Uint8List? qrBytes;
  final DateTime? gateCheckoutAt;
  final String? gateCheckoutByName;
  final VoidCallback onOpenQr;

  @override
  Widget build(BuildContext context) {
    final checkedOut = gateCheckoutAt != null;
    final checkoutLabel = checkedOut
        ? '${DateFormat('dd MMM, HH:mm').format(gateCheckoutAt!.toUtc().add(const Duration(hours: 7)))} WIB'
        : null;

    return Container(
      padding: const EdgeInsets.all(AppTokens.s3),
      decoration: BoxDecoration(
        color: checkedOut ? AppTokens.availableSoft : AppTokens.dueSoonSoft,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(
          color: checkedOut
              ? AppTokens.available.withValues(alpha: 0.4)
              : AppTokens.dueSoon.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: onOpenQr,
            borderRadius: BorderRadius.circular(AppTokens.rSm),
            child: Container(
              width: 60,
              height: 60,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTokens.surface,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
                border: Border.all(color: AppTokens.border),
              ),
              child: qrBytes != null
                  ? Image.memory(qrBytes!, fit: BoxFit.contain)
                  : const Icon(
                      Icons.qr_code_2_rounded,
                      size: 32,
                      color: AppTokens.primary,
                    ),
            ),
          ),
          const SizedBox(width: AppTokens.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Gate Pass & Jam Keluar Pool',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppTokens.textSecondary,
                  ),
                ),
                Text(
                  code,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.primary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  checkedOut
                      ? 'Sah Keluar: $checkoutLabel'
                          '${gateCheckoutByName != null && gateCheckoutByName!.isNotEmpty ? " · $gateCheckoutByName" : ""}'
                      : 'Menunggu Scan Pos Security',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: checkedOut
                        ? AppTokens.available
                        : AppTokens.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: onOpenQr,
                  child: const Text(
                    'Perbesar QR Security →',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.primary,
                    ),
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
