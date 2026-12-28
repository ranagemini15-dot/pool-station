import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/sop_workflow_models.dart';
import '../../core/theme/app_tokens.dart';

const Uuid _kPinUuid = Uuid();

String _viewLabel(String view) {
  switch (view.toUpperCase()) {
    case 'FRONT':
      return 'Depan';
    case 'BACK':
      return 'Belakang';
    case 'LEFT':
      return 'Samping Kiri';
    case 'RIGHT':
      return 'Samping Kanan';
    default:
      return 'Atas / Atap';
  }
}

String _classifyView(double x, double y) {
  if (x < 0.25) return 'FRONT';
  if (x > 0.75) return 'BACK';
  if (y < 0.28) return 'LEFT';
  if (y > 0.72) return 'RIGHT';
  return 'TOP';
}

/// Peta siluet mobil 2D interaktif (CustomPainter, selaras koordinat dengan Web CarDamageMapSvg).
/// - `x`: 0.0 (DEPAN kiri) .. 1.0 (BLKG kanan)
/// - `y`: 0.0 (SAMPING KIRI atas) .. 1.0 (SAMPING KANAN bawah)
class CarDamagePinPad extends StatelessWidget {
  const CarDamagePinPad({
    super.key,
    required this.existingPins,
    required this.newPins,
    required this.onAddPin,
    required this.onRemovePin,
    this.disabled = false,
  });

  final List<DamagePinModel> existingPins;
  final List<DamagePinModel> newPins;
  final void Function(DamagePinModel pin) onAddPin;
  final void Function(String pinId) onRemovePin;
  final bool disabled;

  Future<void> _handleTapUp(
    BuildContext context,
    TapUpDetails details,
    BoxConstraints constraints,
  ) async {
    if (disabled) return;
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    if (w <= 0 || h <= 0) return;
    final x = (details.localPosition.dx / w).clamp(0.04, 0.96);
    final y = (details.localPosition.dy / h).clamp(0.06, 0.94);

    // Cek apakah tap mengenai pin lama (tampilkan info saja, tidak bisa dihapus)
    for (final ep in existingPins) {
      final dx = (ep.x - x).abs();
      final dy = (ep.y - y).abs();
      if (dx < 0.055 && dy < 0.11) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTokens.outOfService,
            content: Text(
              'Pin Lama (${_viewLabel(ep.view)}): ${ep.note.isEmpty ? "Tanpa catatan" : ep.note}',
            ),
          ),
        );
        return;
      }
    }

    final view = _classifyView(x, y);
    final noteCtrl = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Catat Titik Kerusakan (${_viewLabel(view)})',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: noteCtrl,
          autofocus: true,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Catatan Singkat Kerusakan *',
            hintText: 'Contoh: Baret halus 5 cm / penyok bumper',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              final text = noteCtrl.text.trim();
              if (text.length < 2) return;
              Navigator.of(ctx).pop(text);
            },
            child: const Text('Simpan Pin'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();

    if (note != null && note.isNotEmpty) {
      onAddPin(
        DamagePinModel(
          id: _kPinUuid.v4(),
          view: view,
          x: double.parse(x.toStringAsFixed(4)),
          y: double.parse(y.toStringAsFixed(4)),
          note: note,
          isExisting: false,
          createdAt: DateTime.now().toUtc().toIso8601String(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppTokens.s3),
      decoration: BoxDecoration(
        color: AppTokens.subtle,
        borderRadius: BorderRadius.circular(AppTokens.rMd),
        border: Border.all(color: AppTokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.directions_car_filled_outlined,
                size: 16,
                color: AppTokens.primary,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Peta Kerusakan Bodi 2D (Tap untuk Pin)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: AppTokens.s3,
            runSpacing: 4,
            children: [
              _LegendDot(
                color: AppTokens.outOfService,
                label: 'Pin Lama (${existingPins.length})',
              ),
              _LegendDot(
                color: AppTokens.overdue,
                label: 'Temuan Baru (${newPins.length})',
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s2),
          AspectRatio(
            aspectRatio: 2 / 1,
            child: LayoutBuilder(
              builder: (ctx, constraints) {
                return GestureDetector(
                  onTapUp: (d) => _handleTapUp(ctx, d, constraints),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTokens.surface,
                      borderRadius: BorderRadius.circular(AppTokens.rSm),
                      border: Border.all(color: AppTokens.border),
                    ),
                    child: CustomPaint(
                      painter: _CarSilhouettePainter(
                        existingPins: existingPins,
                        newPins: newPins,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          if (newPins.isEmpty && existingPins.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: AppTokens.s2),
              child: Text(
                'Opsional: ketuk area bodi mobil di atas bila ada baret, penyok, atau kerusakan baru.',
                style: TextStyle(
                  fontSize: 10,
                  color: AppTokens.textMuted,
                ),
              ),
            ),
          if (newPins.isNotEmpty) ...[
            const SizedBox(height: AppTokens.s2),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < newPins.length; i++)
                  InputChip(
                    avatar: CircleAvatar(
                      backgroundColor: AppTokens.overdue,
                      child: Text(
                        '${existingPins.length + i + 1}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppTokens.surface,
                        ),
                      ),
                    ),
                    label: Text(
                      '${_viewLabel(newPins[i].view)}: ${newPins[i].note}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    backgroundColor: AppTokens.overdueSoft,
                    side: const BorderSide(color: AppTokens.overdue),
                    onDeleted:
                        disabled ? null : () => onRemovePin(newPins[i].id),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppTokens.textSecondary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _CarSilhouettePainter extends CustomPainter {
  const _CarSilhouettePainter({
    required this.existingPins,
    required this.newPins,
  });

  final List<DamagePinModel> existingPins;
  final List<DamagePinModel> newPins;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 360.0;
    final sy = size.height / 180.0;

    final bodyFill = Paint()..color = AppTokens.subtle;
    final bodyStroke = Paint()
      ..color = AppTokens.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6;
    final roofFill = Paint()..color = AppTokens.surface;
    final glassFill = Paint()..color = AppTokens.primarySoft;
    final glassStroke = Paint()
      ..color = AppTokens.primary.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final wheelFill = Paint()..color = AppTokens.textSecondary;
    final bumperAccent = Paint()
      ..color = AppTokens.primary.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    // Wheels
    for (final rect in [
      Rect.fromLTWH(68 * sx, 18 * sy, 44 * sx, 10 * sy),
      Rect.fromLTWH(242 * sx, 18 * sy, 44 * sx, 10 * sy),
      Rect.fromLTWH(68 * sx, 152 * sy, 44 * sx, 10 * sy),
      Rect.fromLTWH(242 * sx, 152 * sy, 44 * sx, 10 * sy),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(4 * sx)),
        wheelFill,
      );
    }

    // Side mirrors
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(108 * sx, 14 * sy, 12 * sx, 14 * sy),
        Radius.circular(4 * sx),
      ),
      bodyStroke,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(108 * sx, 152 * sy, 12 * sx, 14 * sy),
        Radius.circular(4 * sx),
      ),
      bodyStroke,
    );

    // Outer body
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(28 * sx, 26 * sy, 304 * sx, 128 * sy),
      Radius.circular(36 * sx),
    );
    canvas.drawRRect(outer, bodyFill);
    canvas.drawRRect(outer, bodyStroke);

    // Front bumper curve (left = DEPAN)
    final bumperPath = Path()
      ..moveTo(52 * sx, 30 * sy)
      ..quadraticBezierTo(20 * sx, 90 * sy, 52 * sx, 150 * sy);
    canvas.drawPath(bumperPath, bumperAccent);

    // Cabin / Roof
    final roof = RRect.fromRectAndRadius(
      Rect.fromLTWH(96 * sx, 44 * sy, 158 * sx, 92 * sy),
      Radius.circular(18 * sx),
    );
    canvas.drawRRect(roof, roofFill);
    canvas.drawRRect(roof, bodyStroke);

    // Windshield
    final frontGlass = Path()
      ..moveTo(98 * sx, 48 * sy)
      ..lineTo(122 * sx, 56 * sy)
      ..lineTo(122 * sx, 124 * sy)
      ..lineTo(98 * sx, 132 * sy)
      ..close();
    canvas.drawPath(frontGlass, glassFill);
    canvas.drawPath(frontGlass, glassStroke);

    // Rear glass
    final rearGlass = Path()
      ..moveTo(252 * sx, 50 * sy)
      ..lineTo(234 * sx, 58 * sy)
      ..lineTo(234 * sx, 122 * sy)
      ..lineTo(252 * sx, 130 * sy)
      ..close();
    canvas.drawPath(rearGlass, glassFill);
    canvas.drawPath(rearGlass, glassStroke);

    // Side labels
    _drawLabel(canvas, 'DEPAN', Offset(62 * sx, 90 * sy));
    _drawLabel(canvas, 'BLKG', Offset(294 * sx, 90 * sy));
    _drawLabel(canvas, 'KIRI', Offset(175 * sx, 14 * sy));
    _drawLabel(canvas, 'KANAN', Offset(175 * sx, 166 * sy));

    // Existing pins (gray)
    for (var i = 0; i < existingPins.length; i++) {
      final p = existingPins[i];
      _drawPin(
        canvas,
        Offset(p.x * size.width, p.y * size.height),
        '${i + 1}',
        AppTokens.outOfService,
      );
    }

    // New pins (red)
    for (var i = 0; i < newPins.length; i++) {
      final p = newPins[i];
      _drawPin(
        canvas,
        Offset(p.x * size.width, p.y * size.height),
        '${existingPins.length + i + 1}',
        AppTokens.overdue,
      );
    }
  }

  void _drawLabel(Canvas canvas, String text, Offset center) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: AppTokens.textMuted,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  void _drawPin(Canvas canvas, Offset center, String label, Color color) {
    final borderPaint = Paint()..color = AppTokens.surface;
    final fillPaint = Paint()..color = color;
    canvas.drawCircle(center, 11, borderPaint);
    canvas.drawCircle(center, 9.5, fillPaint);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: AppTokens.surface,
          fontFeatures: [FontFeature.tabularFigures()],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _CarSilhouettePainter oldDelegate) =>
      oldDelegate.existingPins != existingPins ||
      oldDelegate.newPins != newPins;
}
