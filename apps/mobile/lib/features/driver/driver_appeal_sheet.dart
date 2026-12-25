import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/services/driver_notification_provider.dart';
import '../../core/theme/app_tokens.dart';

const List<(String, String, IconData)> kDriverAppealCategories = [
  ('LEAVE_PLAN', 'Rencana Cuti / Izin', Icons.event_busy_rounded),
  ('OTHER_TASK', 'Sudah Ada Tugas Lain', Icons.swap_horiz_rounded),
  ('HEALTH', 'Kendala Kesehatan', Icons.medical_services_outlined),
  ('PERSONAL_URGENT', 'Keperluan Mendesak', Icons.priority_high_rounded),
  ('OTHER', 'Alasan Lainnya', Icons.notes_rounded),
];

String driverAckLabel(String status) {
  switch (status.toUpperCase()) {
    case 'CONFIRMED':
      return 'Dikonfirmasi';
    case 'APPEALED':
      return 'Banding Diajukan';
    case 'APPEAL_APPROVED':
      return 'Banding Disetujui';
    case 'APPEAL_REJECTED':
      return 'Banding Ditolak';
    default:
      return 'Menunggu Konfirmasi';
  }
}

Color driverAckForeground(String status) {
  switch (status.toUpperCase()) {
    case 'CONFIRMED':
      return AppTokens.available;
    case 'APPEALED':
      return AppTokens.maintenance;
    case 'APPEAL_APPROVED':
      return AppTokens.booked;
    case 'APPEAL_REJECTED':
      return AppTokens.overdue;
    default:
      return AppTokens.dueSoon;
  }
}

Color driverAckBackground(String status) {
  switch (status.toUpperCase()) {
    case 'CONFIRMED':
      return AppTokens.availableSoft;
    case 'APPEALED':
      return AppTokens.maintenanceSoft;
    case 'APPEAL_APPROVED':
      return AppTokens.bookedSoft;
    case 'APPEAL_REJECTED':
      return AppTokens.overdueSoft;
    default:
      return AppTokens.dueSoonSoft;
  }
}

/// Reusable Ojol-style Appeal Bottom Sheet for Pool Bookings & Non-Pool Driver Assignments.
Future<bool> showDriverAppealSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String taskKind, // 'pool' | 'assignment'
  required String taskId,
  required String taskTitle,
  required String taskSubtitle,
}) async {
  String category = 'LEAVE_PLAN';
  final reasonCtrl = TextEditingController();
  bool submitting = false;
  String? errorMsg;

  final submitted = await showModalBottomSheet<bool>(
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
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: AppTokens.declineSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.gavel_rounded,
                          size: 20,
                          color: AppTokens.decline,
                        ),
                      ),
                      const SizedBox(width: AppTokens.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Ajukan Banding / Tolak Penugasan',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                            Text(
                              '$taskTitle · $taskSubtitle',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s3),
                  const Text(
                    'Pilih Alasan Banding',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final opt in kDriverAppealCategories)
                        ChoiceChip(
                          avatar: Icon(
                            opt.$3,
                            size: 15,
                            color: category == opt.$1
                                ? AppTokens.decline
                                : AppTokens.textMuted,
                          ),
                          label: Text(
                            opt.$2,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: category == opt.$1
                                  ? AppTokens.decline
                                  : AppTokens.textPrimary,
                            ),
                          ),
                          selected: category == opt.$1,
                          selectedColor: AppTokens.declineSoft,
                          backgroundColor: AppTokens.subtle,
                          side: BorderSide(
                            color: category == opt.$1
                                ? AppTokens.decline
                                : AppTokens.border,
                          ),
                          onSelected: submitting
                              ? null
                              : (_) => setSheetState(() => category = opt.$1),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s3),
                  TextField(
                    controller: reasonCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Penjelasan Detail *',
                      hintText:
                          'Contoh: Sudah mengajukan cuti keluarga tgl 28–30 Des, atau sedang mendampingi Direktur lain.',
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: AppTokens.s2),
                    Text(
                      errorMsg!,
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
                            final reason = reasonCtrl.text.trim();
                            if (reason.length < 5) {
                              setSheetState(
                                () => errorMsg =
                                    'Jelaskan alasan banding minimal 5 karakter.',
                              );
                              return;
                            }
                            setSheetState(() {
                              submitting = true;
                              errorMsg = null;
                            });
                            try {
                              await ref
                                  .read(poolStationApiProvider)
                                  .appealDriverTask(
                                    kind: taskKind,
                                    taskId: taskId,
                                    category: category,
                                    reason: reason,
                                  );
                              await HapticFeedback.mediumImpact();
                              await ref
                                  .read(driverNotificationProvider.notifier)
                                  .refreshNow();
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            } on ApiException catch (e) {
                              setSheetState(() {
                                submitting = false;
                                errorMsg = e.message;
                              });
                            } catch (e) {
                              setSheetState(() {
                                submitting = false;
                                errorMsg = 'Gagal mengirim banding: $e';
                              });
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTokens.decline,
                      foregroundColor: AppTokens.surface,
                    ),
                    icon: const Icon(Icons.send_rounded, size: 17),
                    label: Text(
                      submitting ? 'Mengirim Banding...' : 'Kirim Banding ke GA',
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

  reasonCtrl.dispose();
  return submitted == true;
}

Future<void> showDriverNotificationSheet({
  required BuildContext context,
  required WidgetRef ref,
}) async {
  await ref.read(driverNotificationProvider.notifier).refreshNow();
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
    ),
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      builder: (ctx, scrollCtrl) => Consumer(
        builder: (ctx, ref, _) {
          final state = ref.watch(driverNotificationProvider);
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s3,
                  AppTokens.s2,
                  AppTokens.s2,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Notifikasi Penugasan',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTokens.textPrimary,
                        ),
                      ),
                    ),
                    if (state.unreadCount > 0)
                      TextButton(
                        onPressed: () => ref
                            .read(driverNotificationProvider.notifier)
                            .markAllRead(),
                        child: const Text(
                          'Tandai Semua Dibaca',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: state.items.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(AppTokens.s6),
                          child: Text(
                            'Belum ada notifikasi baru saat ini.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTokens.textSecondary,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollCtrl,
                        itemCount: state.items.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final n = state.items[idx];
                          final timeLabel = n.createdAt != null
                              ? DateFormat('dd MMM, HH:mm')
                                  .format(n.createdAt!.toLocal())
                              : '';
                          final iconColor = n.isEmergency
                              ? AppTokens.overdue
                              : n.notifType == 'TASK_CANCELLED'
                                  ? AppTokens.decline
                                  : AppTokens.primary;
                          final iconBg = n.isEmergency
                              ? AppTokens.overdueSoft
                              : n.notifType == 'TASK_CANCELLED'
                                  ? AppTokens.declineSoft
                                  : AppTokens.primarySoft;

                          return ListTile(
                            tileColor:
                                n.isRead ? AppTokens.surface : AppTokens.primarySoft,
                            onTap: () {
                              if (!n.isRead) {
                                ref
                                    .read(driverNotificationProvider.notifier)
                                    .markRead(n.id);
                              }
                            },
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: iconBg,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                n.isEmergency
                                    ? Icons.emergency_rounded
                                    : n.notifType == 'TASK_CANCELLED'
                                        ? Icons.cancel_outlined
                                        : Icons.assignment_turned_in_outlined,
                                size: 19,
                                color: iconColor,
                              ),
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    n.title,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: n.isRead
                                          ? FontWeight.w600
                                          : FontWeight.w800,
                                      color: AppTokens.textPrimary,
                                    ),
                                  ),
                                ),
                                if (!n.isRead)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppTokens.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 2),
                                Text(
                                  n.body,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTokens.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  timeLabel,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppTokens.textMuted,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
