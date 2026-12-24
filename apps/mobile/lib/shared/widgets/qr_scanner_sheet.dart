import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

/// Bottom sheet providing QR scanning interface + quick-pick / manual entry.
/// Plug in `mobile_scanner` camera widget here when deploying to physical devices.
class QrScannerSheet extends StatefulWidget {
  const QrScannerSheet({
    super.key,
    required this.initialValue,
    this.suggestedQr,
  });

  final String initialValue;
  final String? suggestedQr;

  static Future<String?> show(
    BuildContext context, {
    String initialValue = '',
    String? suggestedQr,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.rLg),
        ),
      ),
      builder: (_) => QrScannerSheet(
        initialValue: initialValue,
        suggestedQr: suggestedQr,
      ),
    );
  }

  @override
  State<QrScannerSheet> createState() => _QrScannerSheetState();
}

class _QrScannerSheetState extends State<QrScannerSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppTokens.s4,
        AppTokens.s3,
        AppTokens.s4,
        AppTokens.s4 + bottomInset,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.border,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTokens.primarySoft,
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  color: AppTokens.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppTokens.s3),
              const Expanded(
                child: Text(
                  'Scan / Masukkan QR Kendaraan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTokens.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.close_rounded,
                  color: AppTokens.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s3),
          Container(
            height: 128,
            decoration: BoxDecoration(
              color: AppTokens.primarySoft,
              borderRadius: BorderRadius.circular(AppTokens.rMd),
              border: Border.all(
                color: AppTokens.primary.withValues(alpha: 0.35),
                width: 1.5,
              ),
            ),
            child: const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.qr_code_2_rounded,
                  size: 52,
                  color: AppTokens.primary,
                ),
                SizedBox(height: 6),
                Text(
                  'Arahkan kamera ke stiker QR di dashboard/kunci unit',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s3),
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'Kode QR Kendaraan',
              hintText: 'Contoh: QR-VEH-D1001SYG',
            ),
          ),
          if (widget.suggestedQr != null && widget.suggestedQr!.isNotEmpty) ...[
            const SizedBox(height: AppTokens.s2),
            OutlinedButton.icon(
              onPressed: () {
                _controller.text = widget.suggestedQr!;
              },
              icon: const Icon(Icons.bolt_rounded, size: 16),
              label: Text('Gunakan QR unit: ${widget.suggestedQr}'),
            ),
          ],
          const SizedBox(height: AppTokens.s3),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
            child: const Text('Konfirmasi Kode QR'),
          ),
        ],
      ),
    );
  }
}
