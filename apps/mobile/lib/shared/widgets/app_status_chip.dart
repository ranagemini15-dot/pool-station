import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

class AppStatusChip extends StatelessWidget {
  const AppStatusChip({
    super.key,
    required this.status,
    this.label,
    this.showDot = true,
  });

  final String status;
  final String? label;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final visual = statusVisualFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: visual.background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: visual.foreground.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: visual.foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label ?? visual.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: visual.foreground,
            ),
          ),
        ],
      ),
    );
  }
}
