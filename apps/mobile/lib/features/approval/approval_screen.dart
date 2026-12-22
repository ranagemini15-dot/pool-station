import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_confirm_dialog.dart';
import '../../shared/widgets/app_status_chip.dart';

class ApprovalScreen extends ConsumerStatefulWidget {
  const ApprovalScreen({super.key});

  @override
  ConsumerState<ApprovalScreen> createState() => _ApprovalScreenState();
}

class _ApprovalScreenState extends ConsumerState<ApprovalScreen> {
  bool _loading = true;
  String? _error;
  List<BookingModel> _pending = const [];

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
      final list = await ref
          .read(poolStationApiProvider)
          .getBookings(status: 'PENDING_APPROVAL');
      if (!mounted) return;
      setState(() => _pending = list);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(BookingModel booking, String decision) async {
    final comment = await AppConfirmDialog.show(
      context,
      title: decision == 'APPROVED'
          ? 'Setujui ${booking.bookingCode}?'
          : 'Tolak ${booking.bookingCode}?',
      description:
          'Tujuan: ${booking.destination} (${formatDateTimeId(booking.startTime)}). Aksi dicatat di Audit Log.',
      confirmLabel: decision == 'APPROVED' ? 'Ya, Setujui' : 'Ya, Tolak',
      destructive: decision == 'REJECTED',
      showCommentField: true,
    );
    if (comment == null || !mounted) return;

    try {
      await ref.read(poolStationApiProvider).approveBooking(
            bookingId: booking.id,
            decision: decision,
            comment: comment,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: decision == 'APPROVED'
              ? AppTokens.available
              : AppTokens.overdue,
          content: Text(
            decision == 'APPROVED'
                ? 'Booking ${booking.bookingCode} disetujui.'
                : 'Booking ${booking.bookingCode} ditolak.',
          ),
        ),
      );
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.overdue,
          content: Text(e.toString()),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.s4),
        children: [
          if (_error != null)
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              margin: const EdgeInsets.only(bottom: AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.overdueSoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Text(
                _error!,
                style: const TextStyle(color: AppTokens.overdue),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_pending.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'Tidak ada pengajuan menunggu approval.',
                  style: TextStyle(color: AppTokens.textSecondary),
                ),
              ),
            )
          else
            for (final b in _pending) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            b.destination,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.textPrimary,
                            ),
                          ),
                        ),
                        AppStatusChip(status: b.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${b.bookingCode} · ${b.tripPurpose} · ${b.driverMode}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${formatDateTimeId(b.startTime)} — ${formatDateTimeId(b.endTime)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    if (b.externalDriverName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Supir eksternal: ${b.externalDriverName} (${b.externalDriverRelation ?? "-"})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTokens.dueSoon,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppTokens.s3),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _decide(b, 'REJECTED'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTokens.overdue,
                              side: const BorderSide(color: AppTokens.overdue),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 16),
                            label: const Text('Tolak'),
                          ),
                        ),
                        const SizedBox(width: AppTokens.s2),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => _decide(b, 'APPROVED'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTokens.available,
                            ),
                            icon: const Icon(Icons.check_rounded, size: 16),
                            label: const Text('Setujui'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTokens.s3),
            ],
        ],
      ),
    );
  }
}
