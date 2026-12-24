import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

class AppConfirmDialog extends StatefulWidget {
  const AppConfirmDialog({
    super.key,
    required this.title,
    required this.description,
    required this.confirmLabel,
    this.destructive = false,
    this.showCommentField = false,
    this.commentHint = 'Tambahkan catatan / alasan (opsional)',
  });

  final String title;
  final String description;
  final String confirmLabel;
  final bool destructive;
  final bool showCommentField;
  final String commentHint;

  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String description,
    required String confirmLabel,
    bool destructive = false,
    bool showCommentField = false,
    String commentHint = 'Tambahkan catatan / alasan (opsional)',
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => AppConfirmDialog(
        title: title,
        description: description,
        confirmLabel: confirmLabel,
        destructive: destructive,
        showCommentField: showCommentField,
        commentHint: commentHint,
      ),
    );
  }

  @override
  State<AppConfirmDialog> createState() => _AppConfirmDialogState();
}

class _AppConfirmDialogState extends State<AppConfirmDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final badgeBg = widget.destructive
        ? AppTokens.overdueSoft
        : AppTokens.primarySoft;
    final badgeFg = widget.destructive
        ? AppTokens.overdue
        : AppTokens.primary;

    return Dialog(
      backgroundColor: AppTokens.surface,
      surfaceTintColor: AppTokens.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.rLg),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.s5,
          AppTokens.s3,
          AppTokens.s5,
          AppTokens.s5,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(null),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: AppTokens.textMuted,
                ),
                visualDensity: VisualDensity.compact,
                tooltip: 'Tutup',
              ),
            ),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: badgeBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                widget.destructive
                    ? Icons.warning_amber_rounded
                    : Icons.event_available_rounded,
                size: 28,
                color: badgeFg,
              ),
            ),
            const SizedBox(height: AppTokens.s4),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTokens.textPrimary,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: AppTokens.s2),
            Text(
              widget.description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppTokens.textSecondary,
              ),
            ),
            if (widget.showCommentField) ...[
              const SizedBox(height: AppTokens.s4),
              TextField(
                controller: _controller,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: widget.commentHint,
                  fillColor: AppTokens.subtle,
                ),
              ),
            ],
            const SizedBox(height: AppTokens.s5),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: widget.destructive
                    ? FilledButton.styleFrom(
                        backgroundColor: AppTokens.overdue,
                        foregroundColor: AppTokens.surface,
                      )
                    : null,
                onPressed: () =>
                    Navigator.of(context).pop(_controller.text.trim()),
                child: Text(widget.confirmLabel),
              ),
            ),
            const SizedBox(height: AppTokens.s1),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(null),
                style: TextButton.styleFrom(
                  foregroundColor: AppTokens.textSecondary,
                ),
                child: const Text('Batal'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
