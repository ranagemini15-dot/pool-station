import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/services/photo_watermark_service.dart';
import '../../core/theme/app_tokens.dart';

/// Metadata panduan per sudut foto wajib Pre/Post-Flight (Anti-Galeri).
({String title, String angleLabel, String tip}) _guideForSlot(String slotKey) {
  switch (slotKey.toUpperCase()) {
    case 'FRONT':
      return (
        title: 'Foto Depan (+ Plat Nomor)',
        angleLabel: 'DEPAN + PLAT',
        tip: 'Pastikan plat nomor depan, lampu utama & bumper utuh dalam bingkai.',
      );
    case 'LEFT':
      return (
        title: 'Foto Samping Kiri',
        angleLabel: 'SAMPING KIRI',
        tip: 'Ambil keseluruhan bodi samping kiri dari bumper depan ke belakang.',
      );
    case 'BACK':
      return (
        title: 'Foto Belakang (+ Plat Nomor)',
        angleLabel: 'BELAKANG + PLAT',
        tip: 'Pastikan plat nomor belakang, lampu rem & kaca belakang terlihat jelas.',
      );
    case 'RIGHT':
      return (
        title: 'Foto Samping Kanan',
        angleLabel: 'SAMPING KANAN',
        tip: 'Ambil keseluruhan bodi samping kanan termasuk velg dan spion.',
      );
    case 'ODOMETER_FUEL':
      return (
        title: 'Foto Odometer & BBM Bar',
        angleLabel: 'ODOMETER & BBM',
        tip: 'Fokus ke angka KM odometer dan bar indikator bahan bakar di panel.',
      );
    default:
      return (
        title: 'Foto Kondisi Kendaraan',
        angleLabel: slotKey.toUpperCase(),
        tip: 'Ambil gambar secara jelas dengan pencahayaan memadai.',
      );
  }
}

/// Bottom sheet panduan kamera (Anti-Galeri: hanya `ImageSource.camera`)
/// yang melakukan burn-in watermark otomatis sebelum mengembalikan data URL.
Future<String?> showGuidedCameraCaptureSheet(
  BuildContext context, {
  required String slotKey,
  required String plateNumber,
  double? latitude,
  double? longitude,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTokens.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppTokens.rLg)),
    ),
    builder: (ctx) => _GuidedCameraSheetBody(
      slotKey: slotKey,
      plateNumber: plateNumber,
      initialLat: latitude,
      initialLon: longitude,
    ),
  );
}

class _GuidedCameraSheetBody extends StatefulWidget {
  const _GuidedCameraSheetBody({
    required this.slotKey,
    required this.plateNumber,
    this.initialLat,
    this.initialLon,
  });

  final String slotKey;
  final String plateNumber;
  final double? initialLat;
  final double? initialLon;

  @override
  State<_GuidedCameraSheetBody> createState() => _GuidedCameraSheetBodyState();
}

class _GuidedCameraSheetBodyState extends State<_GuidedCameraSheetBody> {
  final ImagePicker _picker = ImagePicker();
  double? _lat;
  double? _lon;
  bool _processing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lat = widget.initialLat;
    _lon = widget.initialLon;
    if (_lat == null || _lon == null) {
      _resolveLastKnownLocation();
    }
  }

  Future<void> _resolveLastKnownLocation() async {
    try {
      final pos = await Geolocator.getLastKnownPosition();
      if (pos != null && mounted) {
        setState(() {
          _lat = pos.latitude;
          _lon = pos.longitude;
        });
      }
    } catch (_) {
      // Tetap lanjutkan tanpa koordinat bila di basement / izin lokasi ditunda
    }
  }

  Future<void> _takePhoto() async {
    final guide = _guideForSlot(widget.slotKey);
    setState(() {
      _processing = true;
      _error = null;
    });
    try {
      final shot = await _picker.pickImage(
        source: ImageSource.camera, // Anti-Galeri wajib kamera langsung
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );
      if (shot == null) {
        if (mounted) setState(() => _processing = false);
        return;
      }

      if (_lat == null || _lon == null) {
        await _resolveLastKnownLocation();
      }

      final rawBytes = await shot.readAsBytes();
      final watermarked = await PhotoWatermarkService.burnInWatermark(
        sourceBytes: rawBytes,
        plateNumber: widget.plateNumber,
        angleLabel: guide.angleLabel,
        capturedAt: DateTime.now(),
        latitude: _lat,
        longitude: _lon,
      );

      if (mounted) {
        Navigator.of(context).pop(watermarked);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _processing = false;
          _error = 'Kamera gagal diakses: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final guide = _guideForSlot(widget.slotKey);
    final nowStr = DateFormat('dd MMM yyyy HH:mm').format(DateTime.now());
    final plate = widget.plateNumber.trim().isEmpty
        ? 'UNIT POOL'
        : widget.plateNumber.trim().toUpperCase();
    final gpsStr = (_lat != null && _lon != null)
        ? '${_lat!.toStringAsFixed(5)}, ${_lon!.toStringAsFixed(5)}'
        : 'Offline / Basement';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.camera_enhance_rounded,
                  size: 20,
                  color: AppTokens.primary,
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  child: Text(
                    guide.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.s2,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Anti-Galeri',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.s3),
            // Dark Viewfinder Guide Card
            ClipRRect(
              borderRadius: BorderRadius.circular(AppTokens.rMd),
              child: Container(
                height: 200,
                color: AppTokens.tooltipDark,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CustomPaint(
                      painter: _GuidedOverlayPainter(slotKey: widget.slotKey),
                    ),
                    Positioned(
                      left: AppTokens.s3,
                      right: AppTokens.s3,
                      bottom: AppTokens.s2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.s2,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTokens.tooltipDark.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(AppTokens.rSm),
                          border: Border.all(
                            color: AppTokens.primary.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Text(
                          '$plate · $nowStr WIB · GPS: $gpsStr',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.surface,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTokens.s3),
            Container(
              padding: const EdgeInsets.all(AppTokens.s3),
              decoration: BoxDecoration(
                color: AppTokens.subtle,
                borderRadius: BorderRadius.circular(AppTokens.rSm),
                border: Border.all(color: AppTokens.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppTokens.primary,
                  ),
                  const SizedBox(width: AppTokens.s2),
                  Expanded(
                    child: Text(
                      '${guide.tip} Watermark waktu, plat nomor & GPS akan dibakar permanen ke foto.',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTokens.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppTokens.s2),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTokens.overdue,
                ),
              ),
            ],
            const SizedBox(height: AppTokens.s4),
            Row(
              children: [
                TextButton(
                  onPressed:
                      _processing ? null : () => Navigator.of(context).pop(),
                  child: const Text('Batal'),
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _processing ? null : _takePhoto,
                    icon: _processing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppTokens.surface,
                            ),
                          )
                        : const Icon(Icons.photo_camera_rounded, size: 18),
                    label: Text(
                      _processing
                          ? 'Menempel Watermark...'
                          : 'Ambil Foto Kamera Langsung',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GuidedOverlayPainter extends CustomPainter {
  const _GuidedOverlayPainter({required this.slotKey});

  final String slotKey;

  @override
  void paint(Canvas canvas, Size size) {
    final bracketPaint = Paint()
      ..color = AppTokens.primary
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final wirePaint = Paint()
      ..color = AppTokens.surface.withValues(alpha: 0.42)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    final accentBoxPaint = Paint()
      ..color = AppTokens.dueSoon
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    const pad = 18.0;
    const len = 22.0;

    // 4 Corner framing brackets
    canvas.drawPath(
      Path()
        ..moveTo(pad, pad + len)
        ..lineTo(pad, pad)
        ..lineTo(pad + len, pad),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - pad - len, pad)
        ..lineTo(size.width - pad, pad)
        ..lineTo(size.width - pad, pad + len),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(pad, size.height - 38 - len)
        ..lineTo(pad, size.height - 38)
        ..lineTo(pad + len, size.height - 38),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(size.width - pad - len, size.height - 38)
        ..lineTo(size.width - pad, size.height - 38)
        ..lineTo(size.width - pad, size.height - 38 - len),
      bracketPaint,
    );

    final cx = size.width / 2;
    final cy = (size.height - 32) / 2;

    switch (slotKey.toUpperCase()) {
      case 'FRONT':
      case 'BACK':
        // Front / Back car silhouette wireframe
        final body = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy + 10), width: 156, height: 64),
          const Radius.circular(14),
        );
        final cabin = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy - 26), width: 112, height: 42),
          const Radius.circular(14),
        );
        canvas.drawRRect(cabin, wirePaint);
        canvas.drawRRect(body, wirePaint);
        // Wheels
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx - 68, cy + 40, 26, 14),
            const Radius.circular(4),
          ),
          wirePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(cx + 42, cy + 40, 26, 14),
            const Radius.circular(4),
          ),
          wirePaint,
        );
        // License plate target highlight
        final plateRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy + 20), width: 64, height: 18),
          const Radius.circular(3),
        );
        canvas.drawRRect(plateRect, accentBoxPaint);
        break;
      case 'LEFT':
      case 'RIGHT':
        // Side-profile car wireframe
        final dir = slotKey.toUpperCase() == 'LEFT' ? -1.0 : 1.0;
        final path = Path()
          ..moveTo(cx - 105 * dir, cy + 18)
          ..lineTo(cx - 95 * dir, cy - 4)
          ..lineTo(cx - 48 * dir, cy - 8)
          ..lineTo(cx - 24 * dir, cy - 34)
          ..lineTo(cx + 42 * dir, cy - 34)
          ..lineTo(cx + 76 * dir, cy - 6)
          ..lineTo(cx + 104 * dir, cy + 2)
          ..lineTo(cx + 104 * dir, cy + 18)
          ..close();
        canvas.drawPath(path, wirePaint);
        canvas.drawCircle(Offset(cx - 58 * dir, cy + 20), 17, accentBoxPaint);
        canvas.drawCircle(Offset(cx + 58 * dir, cy + 20), 17, accentBoxPaint);
        break;
      case 'ODOMETER_FUEL':
        // Instrument cluster dials + fuel bar wireframe
        canvas.drawCircle(Offset(cx - 46, cy), 34, wirePaint);
        canvas.drawCircle(Offset(cx + 46, cy), 34, wirePaint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy + 28), width: 68, height: 16),
            const Radius.circular(3),
          ),
          accentBoxPaint,
        );
        // Fuel segments inside center bar
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(
            Rect.fromLTWH(cx - 28 + (i * 15), cy + 23, 10, 10),
            wirePaint,
          );
        }
        break;
      default:
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx, cy), width: 120, height: 80),
          wirePaint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _GuidedOverlayPainter oldDelegate) =>
      oldDelegate.slotKey != slotKey;
}
