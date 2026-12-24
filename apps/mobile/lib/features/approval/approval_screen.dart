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
          'Tujuan: ${booking.destination}\n${formatDateTimeId(booking.startTime)}. Keputusan akan tercatat di Audit Log.',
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
              : AppTokens.decline,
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

  String _initials(String text) {
    final parts = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((e) => e.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'BK';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // MedServ Deep Teal Header Strip + Overlapping Summary Card
          Stack(
            children: [
              Container(
                height: 44,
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
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: _pending.isNotEmpty
                              ? AppTokens.dueSoonSoft
                              : AppTokens.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _pending.isNotEmpty
                              ? Icons.mark_email_unread_outlined
                              : Icons.verified_outlined,
                          color: _pending.isNotEmpty
                              ? AppTokens.dueSoon
                              : AppTokens.primary,
                        ),
                      ),
                      const SizedBox(width: AppTokens.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_pending.length} Menunggu Keputusan',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppTokens.textPrimary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const Text(
                              'Antrean approval & konfirmasi pemohon.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: _loading ? null : _load,
                        tooltip: 'Muat ulang',
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: AppTokens.primary,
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
                if (_error != null)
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
                      _error!,
                      style: const TextStyle(color: AppTokens.overdue),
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
                else if (_pending.isEmpty)
                  AppCard(
                    child: Column(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: AppTokens.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_circle_outline_rounded,
                            color: AppTokens.primary,
                          ),
                        ),
                        const SizedBox(height: AppTokens.s3),
                        const Text(
                          'Tidak ada pengajuan menunggu approval.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTokens.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final b in _pending) ...[
                    // MedServ Incoming Request Card
                    AppCard(
                      padding: EdgeInsets.zero,
                      elevated: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppTokens.s4,
                              vertical: AppTokens.s3,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 14,
                                  color: AppTokens.textMuted,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    formatDateTimeId(b.startTime),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppTokens.textSecondary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                AppStatusChip(status: b.status),
                              ],
                            ),
                          ),
                          const Divider(height: 1, color: AppTokens.border),
                          Padding(
                            padding: const EdgeInsets.all(AppTokens.s4),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: AppTokens.primarySoft,
                                      child: Text(
                                        _initials(b.destination),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: AppTokens.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: AppTokens.s3),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            b.destination,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppTokens.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            b.bookingCode,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppTokens.primary,
                                              fontFeatures: [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppTokens.s3),
                                _MetaRow(
                                  label: 'Keperluan',
                                  value: b.tripPurpose,
                                ),
                                const SizedBox(height: 4),
                                _MetaRow(
                                  label: 'Mode Supir',
                                  value: b.driverMode,
                                ),
                                const SizedBox(height: 4),
                                _MetaRow(
                                  label: 'Selesai',
                                  value: formatDateTimeId(b.endTime),
                                ),
                                if (b.externalDriverName != null) ...[
                                  const SizedBox(height: AppTokens.s2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppTokens.s3,
                                      vertical: AppTokens.s2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTokens.dueSoonSoft,
                                      borderRadius: BorderRadius.circular(
                                        AppTokens.rSm,
                                      ),
                                      border: Border.all(
                                        color: AppTokens.dueSoon
                                            .withValues(alpha: 0.35),
                                      ),
                                    ),
                                    child: Text(
                                      'Supir eksternal: ${b.externalDriverName} (${b.externalDriverRelation ?? "-"})',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: AppTokens.dueSoon,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: AppTokens.s4),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => _decide(b, 'REJECTED'),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: AppTokens.decline,
                                          backgroundColor: AppTokens.surface,
                                          side: const BorderSide(
                                            color: AppTokens.decline,
                                          ),
                                        ),
                                        child: const Text('Tolak'),
                                      ),
                                    ),
                                    const SizedBox(width: AppTokens.s3),
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: () => _decide(b, 'APPROVED'),
                                        child: const Text('Setujui'),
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
                    const SizedBox(height: AppTokens.s3),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 82,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppTokens.textMuted,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTokens.textPrimary,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
