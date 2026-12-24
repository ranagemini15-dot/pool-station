import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/theme/app_tokens.dart';
import 'app_card.dart';
import 'app_status_chip.dart';

class VehicleSelectTile extends StatelessWidget {
  const VehicleSelectTile({
    super.key,
    required this.vehicle,
    this.onBook,
    this.onTap,
  });

  final VehicleModel vehicle;
  final VoidCallback? onBook;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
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
                  Icons.directions_car_rounded,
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
                      vehicle.plateNumber,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${vehicle.brand} ${vehicle.model} · ${vehicle.category}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              AppStatusChip(status: vehicle.status),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppTokens.s3),
            child: Divider(height: 1, color: AppTokens.border),
          ),
          Wrap(
            spacing: AppTokens.s2,
            runSpacing: AppTokens.s2,
            children: [
              AppStatusChip(status: vehicle.ownershipType, showDot: false),
              _InfoBadge(
                icon: Icons.event_seat_rounded,
                label: '${vehicle.seatCapacity} kursi',
              ),
              _InfoBadge(
                icon: Icons.speed_rounded,
                label: '${vehicle.currentOdometerKm} km',
              ),
            ],
          ),
          if (onBook != null) ...[
            const SizedBox(height: AppTokens.s3),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: vehicle.isBookable ? onBook : null,
                icon: const Icon(Icons.calendar_today_rounded, size: 16),
                label: Text(
                  vehicle.isBookable ? 'Ajukan Booking' : 'Tidak Tersedia',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoBadge extends StatelessWidget {
  const _InfoBadge({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTokens.subtle,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTokens.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppTokens.textMuted),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppTokens.textSecondary,
              fontWeight: FontWeight.w500,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
