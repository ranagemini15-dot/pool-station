import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';
import '../../shared/widgets/kpi_tile.dart';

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
    final readyCount = _tasks.where((t) => t.status == 'APPROVED').length;
    final activeTrip = _tasks.where((t) => t.status == 'CHECKED_OUT').firstOrNull;
    final runningCount = _tasks.where((t) => t.status == 'CHECKED_OUT').length;

    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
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
                          color: activeTrip != null
                              ? AppTokens.bookedSoft
                              : AppTokens.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          activeTrip != null
                              ? Icons.gps_fixed_rounded
                              : Icons.gps_off_rounded,
                          color: activeTrip != null
                              ? AppTokens.booked
                              : AppTokens.textSecondary,
                        ),
                      ),
                      const SizedBox(width: AppTokens.s3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeTrip != null
                                  ? 'Pelacakan GPS Aktif'
                                  : 'GPS Siaga (Nonaktif)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: activeTrip != null
                                    ? AppTokens.booked
                                    : AppTokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              activeTrip != null
                                  ? 'Sedang memantau perjalanan ${activeTrip.bookingCode}.'
                                  : 'GPS hanya aktif sejak CHECKED_OUT hingga CHECKED_IN.',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppTokens.textSecondary,
                              ),
                            ),
                          ],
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
                Row(
                  children: [
                    Expanded(
                      child: KpiTile(
                        label: 'Siap Check-Out',
                        value: '$readyCount',
                        icon: Icons.departure_board_rounded,
                        accentColor: AppTokens.primary,
                        accentBackground: AppTokens.primarySoft,
                      ),
                    ),
                    const SizedBox(width: AppTokens.s3),
                    Expanded(
                      child: KpiTile(
                        label: 'Sedang Jalan',
                        value: '$runningCount',
                        icon: Icons.route_rounded,
                        accentColor: AppTokens.booked,
                        accentBackground: AppTokens.bookedSoft,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s4),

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
                else if (_tasks.isEmpty)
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
                            Icons.assignment_outlined,
                            color: AppTokens.primary,
                          ),
                        ),
                        const SizedBox(height: AppTokens.s3),
                        const Text(
                          'Belum ada tugas perjalanan aktif.',
                          style: TextStyle(color: AppTokens.textSecondary),
                        ),
                      ],
                    ),
                  )
                else
                  for (final task in _tasks) ...[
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
                                    formatDateTimeId(task.startTime),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTokens.textSecondary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                AppStatusChip(status: task.status),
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
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: const BoxDecoration(
                                        color: AppTokens.primarySoft,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.directions_car_rounded,
                                        color: AppTokens.primary,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: AppTokens.s3),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            task.destination,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: AppTokens.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            '${task.bookingCode} · ${task.driverMode}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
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
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    onPressed: () => context.go(
                                      '/handover?bookingId=${task.id}',
                                    ),
                                    icon: const Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 18,
                                    ),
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
