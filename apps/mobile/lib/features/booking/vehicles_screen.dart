import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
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
      final items = await ref.read(poolStationApiProvider).getVehicles(
            ownershipType: _ownershipFilter.isEmpty ? null : _ownershipFilter,
          );
      if (!mounted) return;
      setState(() => _vehicles = items);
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

  @override
  Widget build(BuildContext context) {
    final availableCount =
        _vehicles.where((v) => v.status == 'AVAILABLE').length;
    final maintenanceCount =
        _vehicles.where((v) => v.status == 'MAINTENANCE').length;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.s4),
        children: [
          Row(
            children: [
              Expanded(
                child: KpiTile(
                  label: 'Tersedia',
                  value: '$availableCount',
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
                  icon: Icons.build_outlined,
                  accentColor: AppTokens.maintenance,
                  accentBackground: AppTokens.maintenanceSoft,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s3),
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
                borderRadius: BorderRadius.circular(AppTokens.rSm),
                border: Border.all(
                  color: AppTokens.overdue.withValues(alpha: 0.35),
                ),
              ),
              child: Text(
                _error!,
                style: const TextStyle(color: AppTokens.overdue, fontSize: 13),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_vehicles.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  'Belum ada kendaraan yang tersedia.',
                  style: TextStyle(color: AppTokens.textSecondary),
                ),
              ),
            )
          else
            for (final v in _vehicles) ...[
              VehicleSelectTile(
                vehicle: v,
                onBook: () => context.push('/booking/new?vehicleId=${v.id}'),
              ),
              const SizedBox(height: AppTokens.s3),
            ],
        ],
      ),
    );
  }
}
