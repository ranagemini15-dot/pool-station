import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:intl/intl.dart';

import '../theme/app_tokens.dart';

/// Burn-in watermark (plat nomor, sudut foto, waktu WIB, koordinat GPS)
/// langsung ke piksel foto sebelum dienkode & dikirim ke pipeline upload/offline.
class PhotoWatermarkService {
  const PhotoWatermarkService._();

  static Future<String> burnInWatermark({
    required Uint8List sourceBytes,
    required String plateNumber,
    required String angleLabel,
    DateTime? capturedAt,
    double? latitude,
    double? longitude,
  }) async {
    try {
      final codec = await ui.instantiateImageCodec(
        sourceBytes,
        targetWidth: 960,
      );
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final w = image.width.toDouble();
      final h = image.height.toDouble();

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, w, h));

      // Gambar foto asli
      canvas.drawImage(image, ui.Offset.zero, ui.Paint());

      // Area band gelap di bawah foto untuk keterbacaan watermark
      final bandHeight = (h * 0.13).clamp(72.0, 128.0);
      final bandTop = h - bandHeight;
      final bgPaint = ui.Paint()
        ..color = AppTokens.tooltipDark.withValues(alpha: 0.78);
      canvas.drawRect(ui.Rect.fromLTWH(0, bandTop, w, bandHeight), bgPaint);

      // Aksen garis Deep Teal di tepi atas band watermark
      final accentPaint = ui.Paint()..color = AppTokens.primary;
      canvas.drawRect(ui.Rect.fromLTWH(0, bandTop, w, 3.0), accentPaint);

      final localTime = (capturedAt ?? DateTime.now()).toLocal();
      final tsLabel = DateFormat('dd MMM yyyy HH:mm:ss').format(localTime);
      final safePlate = plateNumber.trim().isEmpty
          ? 'UNIT POOL'
          : plateNumber.trim().toUpperCase();
      final gpsText = (latitude != null && longitude != null)
          ? '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}'
          : 'Offline / Basement';

      final fontSizeLine1 = (bandHeight * 0.25).clamp(16.0, 26.0);
      final fontSizeLine2 = (bandHeight * 0.20).clamp(13.0, 21.0);
      final padX = (w * 0.025).clamp(14.0, 28.0);
      final textMaxW = w - (padX * 2);

      final line1Builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.left,
          maxLines: 1,
          ellipsis: '...',
        ),
      )
        ..pushStyle(
          ui.TextStyle(
            color: AppTokens.surface,
            fontSize: fontSizeLine1,
            fontWeight: ui.FontWeight.w700,
          ),
        )
        ..addText('POOL STATION · $safePlate · $angleLabel');
      final p1 = line1Builder.build()
        ..layout(ui.ParagraphConstraints(width: textMaxW));

      final line2Builder = ui.ParagraphBuilder(
        ui.ParagraphStyle(
          textAlign: ui.TextAlign.left,
          maxLines: 1,
          ellipsis: '...',
        ),
      )
        ..pushStyle(
          ui.TextStyle(
            color: AppTokens.surface.withValues(alpha: 0.92),
            fontSize: fontSizeLine2,
            fontWeight: ui.FontWeight.w500,
            fontFeatures: const [ui.FontFeature.tabularFigures()],
          ),
        )
        ..addText('$tsLabel WIB · GPS: $gpsText');
      final p2 = line2Builder.build()
        ..layout(ui.ParagraphConstraints(width: textMaxW));

      final totalTextH = p1.height + 4.0 + p2.height;
      final startY = bandTop + ((bandHeight - totalTextH) / 2).clamp(6.0, 40.0);

      canvas.drawParagraph(p1, ui.Offset(padX, startY));
      canvas.drawParagraph(p2, ui.Offset(padX, startY + p1.height + 4.0));

      final picture = recorder.endRecording();
      final outImage = await picture.toImage(image.width, image.height);
      final byteData = await outImage.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      outImage.dispose();

      if (byteData != null) {
        final outBytes = byteData.buffer.asUint8List();
        return 'data:image/png;base64,${base64Encode(outBytes)}';
      }
    } catch (_) {
      // Fallback aman bila codec gambar gagal di perangkat tertentu
    }
    return 'data:image/jpeg;base64,${base64Encode(sourceBytes)}';
  }
}
