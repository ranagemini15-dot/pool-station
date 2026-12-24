import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

class ChecklistItemTile extends StatelessWidget {
  const ChecklistItemTile({
    super.key,
    required this.label,
    required this.code,
    required this.value,
    required this.isRequired,
    required this.onChanged,
  });

  final String label;
  final String code;
  final bool value;
  final bool isRequired;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppTokens.s2),
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s3,
        vertical: AppTokens.s3,
      ),
      decoration: BoxDecoration(
        color: AppTokens.surface,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(
          color: value
              ? AppTokens.border
              : AppTokens.overdue.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isRequired ? '$label *' : label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTokens.textPrimary,
                  ),
                ),
                if (code.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    code,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTokens.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppTokens.s2),
          _QuickToggleBox(
            icon: Icons.close_rounded,
            tooltip: 'Tandai tidak baik / rusak',
            active: !value,
            activeBg: AppTokens.overdueSoft,
            activeBorder: AppTokens.overdue,
            activeFg: AppTokens.overdue,
            idleBg: AppTokens.overdueSoft.withValues(alpha: 0.45),
            idleFg: AppTokens.overdue.withValues(alpha: 0.6),
            onTap: () => onChanged(false),
          ),
          const SizedBox(width: 6),
          _QuickToggleBox(
            icon: Icons.check_rounded,
            tooltip: 'Tandai baik / normal',
            active: value,
            activeBg: AppTokens.availableSoft,
            activeBorder: AppTokens.available,
            activeFg: AppTokens.available,
            idleBg: AppTokens.subtle,
            idleFg: AppTokens.textMuted,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _QuickToggleBox extends StatelessWidget {
  const _QuickToggleBox({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.activeBg,
    required this.activeBorder,
    required this.activeFg,
    required this.idleBg,
    required this.idleFg,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final Color activeBg;
  final Color activeBorder;
  final Color activeFg;
  final Color idleBg;
  final Color idleFg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppTokens.rSm);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? activeBg : idleBg,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: active
                    ? activeBorder.withValues(alpha: 0.6)
                    : AppTokens.border,
                width: active ? 1.4 : 1,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: active ? activeFg : idleFg,
            ),
          ),
        ),
      ),
    );
  }
}
