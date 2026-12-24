import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/state/session_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';
import '../../shared/widgets/kpi_tile.dart';
import '../../shared/widgets/vehicle_select_tile.dart';

class VehiclesScreen extends ConsumerStatefulWidget {
  const VehiclesScreen({super.key});

  @override
  ConsumerState<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends ConsumerState<VehiclesScreen> {
  String _ownershipFilter = '';
  bool _loading = true;
  String? _error;
  List<VehicleModel> _vehicles = const [];
  List<BookingModel> _bookings = const [];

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
      final vehFuture = api.getVehicles(
        ownershipType: _ownershipFilter.isEmpty ? null : _ownershipFilter,
      );
      final bkgFuture = api.getBookings().catchError((_) => <BookingModel>[]);

      final items = await vehFuture;
      final bookings = await bkgFuture;
      if (!mounted) return;
      setState(() {
        _vehicles = items;
        _bookings = bookings;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Gagal memuat daftar kendaraan: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  BookingModel? get _highlightedBooking {
    final checkedOut =
        _bookings.where((b) => b.status == 'CHECKED_OUT').firstOrNull;
    if (checkedOut != null) return checkedOut;
    return _bookings.where((b) => b.status == 'APPROVED').firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final availableCount =
        _vehicles.where((v) => v.status == 'AVAILABLE').length;
    final maintenanceCount =
        _vehicles.where((v) => v.status == 'MAINTENANCE').length;
    final ownedCount = _vehicles.where((v) => v.ownershipType == 'OWNED').length;
    final rentedCount =
        _vehicles.where((v) => v.ownershipType == 'RENTED').length;
    final highlight = _highlightedBooking;

    final canBook = session.hasPermission('booking:create');
    final canHandover =
        session.hasAnyPermission(const ['handover:view', 'handover:execute']);

    return RefreshIndicator(
      color: AppTokens.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          // MedServ Deep Teal Header Strip + Overlapping Hero Card
          Stack(
            children: [
              Container(
                height: 48,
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
                child: highlight != null
                    ? _UpcomingBookingHero(
                        booking: highlight,
                        canHandover: canHandover,
                        onAction: () =>
                            context.go('/handover?bookingId=${highlight.id}'),
                      )
                    : _FleetReadyHero(
                        totalActive: _vehicles.length,
                        ownedCount: ownedCount,
                        rentedCount: rentedCount,
                        canBook: canBook,
                        onBook: () => context.push('/booking/new'),
                      ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.s4,
              AppTokens.s4,
              AppTokens.s4,
              88,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: KpiTile(
                        label: 'Tersedia',
                        value: '$availableCount',
                        subtitle: 'Siap dipakai di pool',
                        icon: Icons.check_circle_outline_rounded,
                        accentColor: AppTokens.available,
                        accentBackground: AppTokens.availableSoft,
                      ),
                    ),
                    const SizedBox(width: AppTokens.s3),
                    Expanded(
                      child: KpiTile(
                        label: 'Maintenance',
                        value: '$maintenanceCount',
                        subtitle: 'Dalam jadwal servis',
                        icon: Icons.build_outlined,
                        accentColor: AppTokens.maintenance,
                        accentBackground: AppTokens.maintenanceSoft,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppTokens.s4),

                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Daftar Armada',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.textPrimary,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    Text(
                      '${_vehicles.length} unit',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppTokens.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s2),
                Wrap(
                  spacing: AppTokens.s2,
                  children: [
                    for (final entry in const [
                      ('', 'Semua'),
                      ('OWNED', 'Milik Sendiri'),
                      ('RENTED', 'Rental'),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _ownershipFilter == entry.$1,
                        selectedColor: AppTokens.primary,
                        checkmarkColor: AppTokens.surface,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _ownershipFilter == entry.$1
                              ? AppTokens.surface
                              : AppTokens.textSecondary,
                        ),
                        side: BorderSide(
                          color: _ownershipFilter == entry.$1
                              ? AppTokens.primary
                              : AppTokens.border,
                        ),
                        onSelected: (_) {
                          setState(() => _ownershipFilter = entry.$1);
                          _load();
                        },
                      ),
                  ],
                ),

                const SizedBox(height: AppTokens.s3),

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
                      style: const TextStyle(
                        color: AppTokens.overdue,
                        fontSize: 13,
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
                else if (_vehicles.isEmpty)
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
                            Icons.directions_car_outlined,
                            color: AppTokens.primary,
                          ),
                        ),
                        const SizedBox(height: AppTokens.s3),
                        const Text(
                          'Belum ada kendaraan yang sesuai filter.',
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
                  for (final v in _vehicles) ...[
                    VehicleSelectTile(
                      vehicle: v,
                      onBook: canBook
                          ? () => context.push('/booking/new?vehicleId=${v.id}')
                          : null,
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

class _UpcomingBookingHero extends StatelessWidget {
  const _UpcomingBookingHero({
    required this.booking,
    required this.canHandover,
    required this.onAction,
  });

  final BookingModel booking;
  final bool canHandover;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final isRunning = booking.status == 'CHECKED_OUT';
    return AppCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTokens.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isRunning
                      ? Icons.navigation_rounded
                      : Icons.event_available_rounded,
                  color: AppTokens.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppTokens.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isRunning ? 'Perjalanan Aktif' : 'Trip Berikutnya',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTokens.primary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      booking.destination,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              AppStatusChip(status: booking.status),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppTokens.s3),
            child: Divider(height: 1, color: AppTokens.border),
          ),
          Row(
            children: [
              const Icon(
                Icons.confirmation_number_outlined,
                size: 15,
                color: AppTokens.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                booking.bookingCode,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.primary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: AppTokens.s3),
              const Icon(
                Icons.schedule_rounded,
                size: 15,
                color: AppTokens.textMuted,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  formatDateTimeId(booking.startTime),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTokens.textSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s3),
          if (canHandover)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                label: Text(
                  isRunning ? 'Buka Check-In QR' : 'Buka Check-Out QR',
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s3,
                vertical: AppTokens.s2,
              ),
              decoration: BoxDecoration(
                color: AppTokens.primarySoft,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.qr_code_2_rounded,
                    size: 18,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(width: AppTokens.s2),
                  Expanded(
                    child: Text(
                      (booking.gatePassQr != null &&
                              booking.gatePassQr!.isNotEmpty)
                          ? 'Gate Pass: ${booking.gatePassQr} — tunjukkan ke Pos Security.'
                          : 'Tunjukkan kode booking ini ke Pos Security untuk serah terima unit.',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTokens.primary,
                        fontFeatures: [FontFeature.tabularFigures()],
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

class _FleetReadyHero extends StatelessWidget {
  const _FleetReadyHero({
    required this.totalActive,
    required this.ownedCount,
    required this.rentedCount,
    required this.canBook,
    required this.onBook,
  });

  final int totalActive;
  final int ownedCount;
  final int rentedCount;
  final bool canBook;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTokens.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.directions_car_filled_rounded,
                  color: AppTokens.primary,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppTokens.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Ringkasan Pool',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTokens.primary,
                      ),
                    ),
                    Text(
                      '$totalActive Unit Terdaftar',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '$ownedCount OWNED · $rentedCount RENTED',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (canBook) ...[
            const SizedBox(height: AppTokens.s3),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onBook,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Ajukan Booking Baru'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
