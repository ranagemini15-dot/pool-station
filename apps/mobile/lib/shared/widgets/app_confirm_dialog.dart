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
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.description,
            style: const TextStyle(
              fontSize: 13,
              color: AppTokens.textSecondary,
            ),
          ),
          if (widget.showCommentField) ...[
            const SizedBox(height: AppTokens.s3),
            TextField(
              controller: _controller,
              maxLines: 3,
              decoration: InputDecoration(hintText: widget.commentHint),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(backgroundColor: AppTokens.overdue)
              : null,
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
