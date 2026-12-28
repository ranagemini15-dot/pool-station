import 'package:material_ui/material_ui.dart';

import '../../core/models/sop_workflow_models.dart';
import '../../core/theme/app_tokens.dart';

/// Banner temuan terbuka (`ops_issues`) yang wajib diketahui/di-acknowledge supir
/// pada tahap Pre-Flight sebelum kendaraan berangkat.
class PreflightOpenDefectsBanner extends StatelessWidget {
  const PreflightOpenDefectsBanner({
    super.key,
    required this.openDefects,
    required this.acknowledged,
    required this.onToggleAcknowledge,
    this.disabled = false,
  });

  final List<PreflightOpenDefectModel> openDefects;
  final bool acknowledged;
  final ValueChanged<bool> onToggleAcknowledge;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    if (openDefects.isEmpty) return const SizedBox.shrink();

    final hasCritical = openDefects.any(
      (d) => d.isUnsafeToDrive || d.priority == 'CRITICAL',
    );
    final bgColor =
        hasCritical ? AppTokens.overdueSoft : AppTokens.dueSoonSoft;
    final borderColor =
        hasCritical ? AppTokens.overdue : AppTokens.dueSoon;
    final fgColor =
        hasCritical ? AppTokens.overdue : AppTokens.maintenance;

    return Container(
      padding: const EdgeInsets.all(AppTokens.s3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 18, color: fgColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Perhatian: ${openDefects.length} Temuan Terbuka pada Unit',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: fgColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final d in openDefects)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    margin: const EdgeInsets.only(right: 6, top: 1),
                    decoration: BoxDecoration(
                      color: AppTokens.surface,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: borderColor.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      d.priority,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: fgColor,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${d.issueNumber} — ${d.title}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            activeColor: fgColor,
            value: acknowledged,
            onChanged: disabled
                ? null
                : (v) => onToggleAcknowledge(v ?? false),
            title: Text(
              'Saya mengetahui dan menyetujui ${openDefects.length} temuan terbuka pada unit ini sebelum berangkat.',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTokens.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu verifikasi singkat pasca-perbaikan Work Order oleh supir.
class PendingRepairVerificationCard extends StatelessWidget {
  const PendingRepairVerificationCard({
    super.key,
    required this.verifications,
    required this.verifiedIds,
    required this.verifyingId,
    required this.onVerify,
  });

  final List<PendingRepairVerificationModel> verifications;
  final Set<String> verifiedIds;
  final String? verifyingId;
  final Future<void> Function(String issueId) onVerify;

  @override
  Widget build(BuildContext context) {
    if (verifications.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(AppTokens.s3),
      decoration: BoxDecoration(
        color: AppTokens.primarySoft,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(color: AppTokens.primary.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.build_circle_outlined, size: 17, color: AppTokens.primary),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Verifikasi Perbaikan Work Order',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final v in verifications) ...[
            Builder(
              builder: (_) {
                final isDone = verifiedIds.contains(v.id);
                final isBusy = verifyingId == v.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${v.issueNumber} · ${v.title}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                            if (v.resolutionNotes.isNotEmpty)
                              Text(
                                v.resolutionNotes,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppTokens.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (isDone)
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: AppTokens.available,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'Terverifikasi',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: AppTokens.available,
                              ),
                            ),
                          ],
                        )
                      else
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 32),
                          ),
                          onPressed: isBusy ? null : () => onVerify(v.id),
                          child: Text(
                            isBusy ? 'Proses...' : 'Konfirmasi OK',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
