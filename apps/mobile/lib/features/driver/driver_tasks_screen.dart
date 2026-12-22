import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';

class DriverTasksScreen extends ConsumerStatefulWidget {
  const DriverTasksScreen({super.key});

  @override
  ConsumerState<DriverTasksScreen> createState() => _DriverTasksScreenState();
}

class _DriverTasksScreenState extends ConsumerState<DriverTasksScreen> {
  bool _loading = true;
  String? _error;
  List<BookingModel> _tasks = const [];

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
      final all = await ref.read(poolStationApiProvider).getBookings();
      if (!mounted) return;
      setState(() {
        _tasks = all
            .where((b) => b.status == 'APPROVED' || b.status == 'CHECKED_OUT')
            .toList();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTrip = _tasks.any((t) => t.status == 'CHECKED_OUT');
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.s4),
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppTokens.s3),
            child: Row(
              children: [
                Icon(
                  activeTrip
                      ? Icons.gps_fixed_rounded
                      : Icons.gps_off_rounded,
                  color: activeTrip
                      ? AppTokens.booked
                      : AppTokens.textSecondary,
                ),
                const SizedBox(width: AppTokens.s3),
                Expanded(
                  child: Text(
                    activeTrip
                        ? 'Pelacakan GPS aktif (perjalanan sedang CHECKED_OUT).'
                        : 'Pelacakan GPS nonaktif (hanya aktif sejak CHECKED_OUT hingga CHECKED_IN).',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s3),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: AppTokens.overdue)),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'Belum ada tugas perjalanan aktif.',
                  style: TextStyle(color: AppTokens.textSecondary),
                ),
              ),
            )
          else
            for (final task in _tasks) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.destination,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        AppStatusChip(status: task.status),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${task.bookingCode} · ${formatDateTimeId(task.startTime)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.go('/handover'),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                        label: Text(
                          task.status == 'APPROVED'
                              ? 'Lanjut Check-Out QR'
                              : 'Lanjut Check-In QR',
                        ),
                      ),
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
