import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/offline_db.dart';
import '../../core/sync/offline_sync_service.dart';
import '../../core/theme/app_tokens.dart';

/// Banner ringkas status antrean SQLite offline menggunakan token AppTokens (tanpa hardcoded hex).
class OfflineSyncBanner extends ConsumerWidget {
  const OfflineSyncBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(offlineSyncProvider);
    if (!sync.hasAnyActivity) return const SizedBox.shrink();

    final hasConflict = sync.conflictCount > 0;
    final hasFailed = sync.failedCount > 0;

    final Color bg;
    final Color fg;
    final IconData icon;
    final String title;

    if (sync.isSyncing) {
      bg = AppTokens.primarySoft;
      fg = AppTokens.primary;
      icon = Icons.sync_rounded;
      title = 'Menyinkronkan antrean offline...';
    } else if (hasConflict) {
      bg = AppTokens.overdueSoft;
      fg = AppTokens.overdue;
      icon = Icons.warning_amber_rounded;
      title = '${sync.conflictCount} konflik perlu ditinjau';
    } else if (hasFailed) {
      bg = AppTokens.maintenanceSoft;
      fg = AppTokens.maintenance;
      icon = Icons.error_outline_rounded;
      title = '${sync.failedCount} gagal dikirim · ${sync.pendingCount} menunggu';
    } else if (sync.pendingCount > 0) {
      bg = AppTokens.dueSoonSoft;
      fg = AppTokens.maintenance;
      icon = Icons.cloud_off_rounded;
      title = sync.gpsBufferedCount > 0
          ? '${sync.pendingCount} data & ${sync.gpsBufferedCount} titik GPS menunggu sinyal'
          : '${sync.pendingCount} data menunggu sinyal';
    } else {
      bg = AppTokens.primarySoft;
      fg = AppTokens.primary;
      icon = Icons.gps_fixed_rounded;
      title = '${sync.gpsBufferedCount} titik GPS menunggu backfill';
    }

    return Material(
      color: bg,
      child: InkWell(
        onTap: () => showOfflineQueueSheet(context),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.s4,
            vertical: AppTokens.s2,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: fg.withValues(alpha: 0.25)),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 17, color: fg),
              const SizedBox(width: AppTokens.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: fg,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Text(
                      'Ketuk untuk melihat antrean lokal',
                      style: TextStyle(
                        fontSize: 10,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.s2),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  minimumSize: const Size(0, 30),
                  foregroundColor: fg,
                ),
                onPressed: sync.isSyncing
                    ? null
                    : () async {
                        final res = await ref
                            .read(offlineSyncProvider.notifier)
                            .syncNow();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: res.conflicts > 0
                                ? AppTokens.overdue
                                : AppTokens.primary,
                            content: Text(
                              res.syncedTx > 0 || res.syncedGps > 0
                                  ? '${res.syncedTx} transaksi & ${res.syncedGps} titik GPS berhasil disinkronkan.'
                                  : res.conflicts > 0
                                      ? 'Ada ${res.conflicts} item konflik — tinjau daftar antrean.'
                                      : 'Belum ada item yang siap dikirim / sinyal belum stabil.',
                            ),
                          ),
                        );
                      },
                child: const Text(
                  'Sinkronkan',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showOfflineQueueSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
    ),
    builder: (ctx) => const _OfflineQueueSheetContent(),
  );
}

class _OfflineQueueSheetContent extends ConsumerWidget {
  const _OfflineQueueSheetContent();

  String _fmtCreated(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('dd MMM HH:mm').format(dt.toLocal());
  }

  (String, Color, Color) _statusVisual(String status) {
    switch (status) {
      case 'CONFLICT':
        return ('KONFLIK', AppTokens.overdue, AppTokens.overdueSoft);
      case 'FAILED':
        return ('GAGAL', AppTokens.overdue, AppTokens.overdueSoft);
      case 'UPLOADING_MEDIA':
        return ('UNGGAH FOTO', AppTokens.primary, AppTokens.primarySoft);
      case 'SYNCING':
        return ('MENGIRIM', AppTokens.primary, AppTokens.primarySoft);
      default:
        return ('MENUNGGU', AppTokens.maintenance, AppTokens.dueSoonSoft);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sync = ref.watch(offlineSyncProvider);
    final items = sync.items;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Antrean Offline Lokal',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: sync.isSyncing
                        ? null
                        : () =>
                            ref.read(offlineSyncProvider.notifier).syncNow(),
                    icon: const Icon(Icons.sync_rounded, size: 16),
                    label: Text(
                      sync.isSyncing ? 'Mengirim...' : 'Sinkronkan Sekarang',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tersimpan lokal di SQLite · GPS tertunda: ${sync.gpsBufferedCount} titik',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTokens.textSecondary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: AppTokens.s3),
              if (items.isEmpty)
                Container(
                  padding: const EdgeInsets.all(AppTokens.s4),
                  decoration: BoxDecoration(
                    color: AppTokens.subtle,
                    borderRadius: BorderRadius.circular(AppTokens.rMd),
                  ),
                  child: const Text(
                    'Tidak ada transaksi tertunda di antrean offline.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTokens.textSecondary,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppTokens.s2),
                    itemBuilder: (_, idx) {
                      final OfflineSyncItem item = items[idx];
                      final vis = _statusVisual(item.status);
                      final isProblem =
                          item.status == 'CONFLICT' || item.status == 'FAILED';
                      return Container(
                        padding: const EdgeInsets.all(AppTokens.s3),
                        decoration: BoxDecoration(
                          color: AppTokens.surface,
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                          border: Border.all(
                            color: isProblem
                                ? vis.$2.withValues(alpha: 0.45)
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
                                    item.actionLabel,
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
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: vis.$3,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    vis.$1,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: vis.$2,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Dibuat: ${_fmtCreated(item.clientCreatedAt)} · Percobaan: ${item.retryCount}/8',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTokens.textMuted,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            if (item.lastError != null &&
                                item.lastError!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(AppTokens.s2),
                                decoration: BoxDecoration(
                                  color: vis.$3,
                                  borderRadius:
                                      BorderRadius.circular(AppTokens.rSm),
                                ),
                                child: Text(
                                  item.lastError!,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: vis.$2,
                                  ),
                                ),
                              ),
                            ],
                            if (isProblem) ...[
                              const SizedBox(height: AppTokens.s2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTokens.decline,
                                    ),
                                    onPressed: () => ref
                                        .read(offlineSyncProvider.notifier)
                                        .discardItem(item.clientTxId),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Buang Item'),
                                  ),
                                  const SizedBox(width: AppTokens.s1),
                                  FilledButton.tonalIcon(
                                    onPressed: () => ref
                                        .read(offlineSyncProvider.notifier)
                                        .retryItem(item.clientTxId),
                                    icon: const Icon(
                                      Icons.refresh_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
