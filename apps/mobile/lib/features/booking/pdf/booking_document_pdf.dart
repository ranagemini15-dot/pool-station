import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/models/booking_print_payload_model.dart';
import '../../../core/theme/app_tokens.dart';

enum DocumentPaperMode { a4, thermal80 }

class BookingDocumentPdfBuilder {
  const BookingDocumentPdfBuilder._();

  static PdfPageFormat pageFormatFor(DocumentPaperMode mode) {
    if (mode == DocumentPaperMode.thermal80) {
      return PdfPageFormat.roll80;
    }
    return PdfPageFormat.a4;
  }

  static String suggestedFileName(BookingPrintPayloadModel payload) {
    final safeNum = payload.documentNumber
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    return '${safeNum.isEmpty ? payload.booking.bookingCode : safeNum}.pdf';
  }

  static String _fmtDateTime(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd MMM yyyy, HH:mm').format(dt.toLocal());
  }

  static String _fmtKm(int km) {
    return '${NumberFormat('#,##0').format(km)} km';
  }

  static String _docTitle(String docType) {
    switch (docType.toUpperCase()) {
      case 'GATE_PASS':
        return 'SLIP GATE PASS SECURITY';
      case 'WAIVER':
        return 'SURAT PERNYATAAN TANGGUNG JAWAB';
      default:
        return 'SURAT JALAN KENDARAAN';
    }
  }

  static Future<Uint8List> buildBytes(
    BookingPrintPayloadModel payload, {
    required DocumentPaperMode paperMode,
  }) async {
    final isThermal = paperMode == DocumentPaperMode.thermal80;
    final regularFont = isThermal ? pw.Font.courier() : pw.Font.helvetica();
    final boldFont =
        isThermal ? pw.Font.courierBold() : pw.Font.helveticaBold();

    final primaryColor = PdfColor.fromInt(AppTokens.primary.toARGB32());
    final borderColor = PdfColor.fromInt(AppTokens.border.toARGB32());
    final textDark = PdfColor.fromInt(AppTokens.textPrimary.toARGB32());
    final textMuted = PdfColor.fromInt(AppTokens.textSecondary.toARGB32());

    final qrBytes = payload.qrImageBytes;
    final qrImage = qrBytes != null ? pw.MemoryImage(qrBytes) : null;

    final baseStyle = pw.TextStyle(
      font: regularFont,
      fontSize: isThermal ? 8.0 : 9.5,
      color: textDark,
    );
    final boldStyle = pw.TextStyle(
      font: boldFont,
      fontSize: isThermal ? 8.5 : 9.5,
      color: textDark,
    );
    final mutedStyle = pw.TextStyle(
      font: regularFont,
      fontSize: isThermal ? 7.2 : 8.2,
      color: textMuted,
    );

    final doc = pw.Document(
      title: '${_docTitle(payload.documentType)} - ${payload.booking.bookingCode}',
      author: payload.tenant.name,
    );

    if (isThermal) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.roll80,
          margin: const pw.EdgeInsets.all(5 * PdfPageFormat.mm),
          build: (ctx) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Center(
                child: pw.Text(
                  payload.tenant.name.toUpperCase(),
                  style: pw.TextStyle(
                    font: boldFont,
                    fontSize: 10,
                    color: textDark,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.Center(
                child: pw.Text(
                  '${payload.tenant.poolName} · GA: ${payload.tenant.emergencyPhone}',
                  style: mutedStyle,
                  textAlign: pw.TextAlign.center,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 3),
                decoration: pw.BoxDecoration(
                  border: pw.Border.symmetric(
                    horizontal: pw.BorderSide(color: textDark, width: 1),
                  ),
                ),
                child: pw.Column(
                  children: [
                    pw.Text(
                      _docTitle(payload.documentType),
                      style: boldStyle,
                      textAlign: pw.TextAlign.center,
                    ),
                    pw.Text(
                      payload.documentNumber,
                      style: mutedStyle,
                      textAlign: pw.TextAlign.center,
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 6),
              _kvRow('PLAT', payload.vehicle.plateNumber, boldStyle, boldStyle),
              _kvRow(
                'UNIT',
                '${payload.vehicle.brandModel} (${payload.vehicle.ownershipType})',
                mutedStyle,
                baseStyle,
              ),
              _kvRow(
                'BOOKING',
                payload.booking.bookingCode,
                mutedStyle,
                boldStyle,
              ),
              _kvRow(
                'STATUS',
                '${payload.booking.status} [${payload.booking.tripPurpose}]',
                mutedStyle,
                baseStyle,
              ),
              pw.Divider(color: borderColor, thickness: 0.6),
              _kvRow(
                'PEMOHON',
                '${payload.booking.requesterName} (${payload.booking.requesterDepartment})',
                mutedStyle,
                baseStyle,
              ),
              _kvRow(
                'PENGEMUDI',
                '${payload.driver.fullName} (${payload.driver.driverMode})',
                mutedStyle,
                baseStyle,
              ),
              _kvRow('TUJUAN', payload.booking.destination, mutedStyle, baseStyle),
              _kvRow(
                'KELUAR',
                _fmtDateTime(payload.booking.startTime),
                mutedStyle,
                baseStyle,
              ),
              _kvRow(
                'EST.MSK',
                _fmtDateTime(payload.booking.endTime),
                mutedStyle,
                baseStyle,
              ),
              if (qrImage != null) ...[
                pw.SizedBox(height: 6),
                pw.Center(
                  child: pw.Image(qrImage, width: 92, height: 92),
                ),
                pw.Center(
                  child: pw.Text(
                    payload.qrVerifyToken,
                    style: mutedStyle,
                  ),
                ),
                pw.Center(
                  child: pw.Text(
                    'Scan Validasi Pos Security',
                    style: mutedStyle,
                  ),
                ),
              ],
              pw.SizedBox(height: 6),
              pw.Divider(color: textDark, thickness: 0.6),
              pw.Text(
                '[ ] Kunci  [ ] STNK  [ ] KIR  [ ] E-Toll (${payload.vehicle.fleetCardNo ?? "-"})',
                style: mutedStyle,
              ),
              pw.SizedBox(height: 5),
              pw.Text('KELUAR : ____:____  KM: __________', style: baseStyle),
              pw.Text('PARAF  : ________________________', style: baseStyle),
              pw.SizedBox(height: 4),
              pw.Text('MASUK  : ____:____  KM: __________', style: baseStyle),
              pw.Text('PARAF  : ________________________', style: baseStyle),
              pw.SizedBox(height: 6),
              pw.Divider(color: borderColor, thickness: 0.5),
              pw.Text(
                '*Simpan slip ini di Pos Security s/d Check-In.',
                style: mutedStyle,
              ),
              pw.Text(
                'Cetak: ${_fmtDateTime(payload.printedAt)} · ${payload.printedByName}',
                style: mutedStyle,
              ),
            ],
          ),
        ),
      );
    } else {
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(14 * PdfPageFormat.mm),
          build: (ctx) => [
            // Header A4
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 8),
              decoration: pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: primaryColor, width: 1.8),
                ),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          payload.tenant.name.toUpperCase(),
                          style: pw.TextStyle(
                            font: boldFont,
                            fontSize: 14,
                            color: textDark,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          '${payload.tenant.poolName} · Hotline GA: ${payload.tenant.emergencyPhone}',
                          style: mutedStyle,
                        ),
                      ],
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        _docTitle(payload.documentType),
                        style: pw.TextStyle(
                          font: boldFont,
                          fontSize: 12,
                          color: primaryColor,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        payload.documentNumber,
                        style: pw.TextStyle(
                          font: pw.Font.courierBold(),
                          fontSize: 9,
                          color: textDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 12),

            // Ringkasan Booking + QR
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderColor, width: 0.8),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        _kvRow(
                          'Kode Booking',
                          payload.booking.bookingCode,
                          mutedStyle,
                          boldStyle,
                        ),
                        _kvRow(
                          'Status Sistem',
                          '${payload.booking.status} (${payload.booking.tripPurpose})',
                          mutedStyle,
                          boldStyle,
                        ),
                        _kvRow(
                          'Plat Nomor',
                          payload.vehicle.plateNumber,
                          mutedStyle,
                          pw.TextStyle(
                            font: boldFont,
                            fontSize: 12,
                            color: primaryColor,
                          ),
                        ),
                        _kvRow(
                          'Unit Armada',
                          '${payload.vehicle.brandModel} (${payload.vehicle.ownershipType})',
                          mutedStyle,
                          baseStyle,
                        ),
                        _kvRow(
                          'Odometer Terakhir',
                          _fmtKm(payload.vehicle.lastOdometerKm),
                          mutedStyle,
                          baseStyle,
                        ),
                        _kvRow(
                          'Jadwal',
                          '${_fmtDateTime(payload.booking.startTime)} - ${_fmtDateTime(payload.booking.endTime)}',
                          mutedStyle,
                          baseStyle,
                        ),
                      ],
                    ),
                  ),
                  if (qrImage != null) ...[
                    pw.SizedBox(width: 12),
                    pw.Container(
                      padding: const pw.EdgeInsets.all(6),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: borderColor, width: 0.8),
                        borderRadius: pw.BorderRadius.circular(6),
                      ),
                      child: pw.Column(
                        children: [
                          pw.Image(qrImage, width: 82, height: 82),
                          pw.SizedBox(height: 3),
                          pw.Text(
                            payload.qrVerifyToken,
                            style: pw.TextStyle(
                              font: pw.Font.courier(),
                              fontSize: 7.2,
                              color: textMuted,
                            ),
                          ),
                          pw.Text(
                            'Scan Pos Security',
                            style: pw.TextStyle(
                              font: regularFont,
                              fontSize: 7,
                              color: textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            pw.SizedBox(height: 10),

            // Pemohon & Pengemudi (2 kolom)
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: borderColor, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('PEMOHON & PERJALANAN', style: boldStyle),
                        pw.SizedBox(height: 5),
                        pw.Text(
                          '${payload.booking.requesterName} (${payload.booking.requesterDepartment})',
                          style: boldStyle,
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'Tujuan: ${payload.booking.destination} (${payload.booking.passengerCount} org)',
                          style: baseStyle,
                        ),
                        if (payload.booking.costCenterCode.isNotEmpty)
                          pw.Text(
                            'Cost Center: ${payload.booking.costCenterCode}',
                            style: mutedStyle,
                          ),
                        if (payload.vehicle.vendorEmergencyPhone != null)
                          pw.Text(
                            'Darurat Vendor Rental: ${payload.vehicle.vendorEmergencyPhone}',
                            style: mutedStyle,
                          ),
                      ],
                    ),
                  ),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: borderColor, width: 0.8),
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'PENGEMUDI (${payload.driver.driverMode})',
                          style: boldStyle,
                        ),
                        pw.SizedBox(height: 5),
                        pw.Text(
                          '${payload.driver.fullName} (${payload.driver.phone})',
                          style: boldStyle,
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'SIM: ${payload.driver.simNumberMasked}',
                          style: baseStyle,
                        ),
                        if (payload.driver.relation != null)
                          pw.Text(
                            'Hubungan: ${payload.driver.relation}',
                            style: mutedStyle,
                          ),
                        if (payload.driver.ktpNumberMasked != null)
                          pw.Text(
                            'KTP: ${payload.driver.ktpNumberMasked}',
                            style: mutedStyle,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // Klausul Waiver bila WAIVER
            if (payload.documentType.toUpperCase() == 'WAIVER') ...[
              pw.SizedBox(height: 10),
              pw.Container(
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: borderColor, width: 0.8),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'PERNYATAAN TANGGUNG JAWAB PEMINJAM',
                      style: boldStyle,
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      '1. Pemohon bertanggung jawab penuh atas keselamatan unit, kelengkapan (STNK/KIR/kartu e-toll), dan seluruh risiko selama masa peminjaman.',
                      style: baseStyle,
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '2. Biaya BBM, e-toll, parkir, serta denda tilang/E-TLE untuk perjalanan pribadi merupakan tanggungan pribadi pemohon.',
                      style: baseStyle,
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      '3. Segala kerusakan atau klaim asuransi yang timbul akibat kelalaian pengemudi tunduk pada kebijakan armada perusahaan.',
                      style: baseStyle,
                    ),
                    pw.SizedBox(height: 18),
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
                      children: [
                        pw.Column(
                          children: [
                            pw.Text('Pemohon / Penanggung Jawab', style: mutedStyle),
                            pw.SizedBox(height: 36),
                            pw.Container(
                              width: 150,
                              decoration: pw.BoxDecoration(
                                border: pw.Border(
                                  top: pw.BorderSide(color: textDark, width: 0.8),
                                ),
                              ),
                              padding: const pw.EdgeInsets.only(top: 3),
                              child: pw.Text(
                                payload.booking.requesterName,
                                style: boldStyle,
                                textAlign: pw.TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                        pw.Column(
                          children: [
                            pw.Text('Verifikasi Admin GA / Security', style: mutedStyle),
                            pw.SizedBox(height: 36),
                            pw.Container(
                              width: 150,
                              decoration: pw.BoxDecoration(
                                border: pw.Border(
                                  top: pw.BorderSide(color: textDark, width: 0.8),
                                ),
                              ),
                              padding: const pw.EdgeInsets.only(top: 3),
                              child: pw.Text(
                                '( ________________________ )',
                                style: mutedStyle,
                                textAlign: pw.TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            pw.SizedBox(height: 10),

            // Kotak Serah Terima Pos Security
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderColor, width: 0.8),
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'VERIFIKASI GERBANG (POS SECURITY)',
                    style: boldStyle,
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    '[ ] Kunci Utama    [ ] STNK    [ ] KIR (Box)    [ ] Kartu E-Toll (${payload.vehicle.fleetCardNo ?? "-"})',
                    style: baseStyle,
                  ),
                  pw.SizedBox(height: 8),
                  pw.Row(
                    children: [
                      pw.Expanded(
                        child: pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: borderColor, width: 0.7),
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('KELUAR POOL (CHECK-OUT)', style: boldStyle),
                              pw.SizedBox(height: 5),
                              pw.Text('Jam / KM : ____:____ / ____________ km', style: baseStyle),
                              pw.SizedBox(height: 3),
                              pw.Text('BBM      : [ ] E  [ ] 1/4  [ ] 1/2  [ ] 3/4  [ ] F', style: baseStyle),
                              pw.SizedBox(height: 8),
                              pw.Text('Paraf Security : _____________________', style: baseStyle),
                            ],
                          ),
                        ),
                      ),
                      pw.SizedBox(width: 8),
                      pw.Expanded(
                        child: pw.Container(
                          padding: const pw.EdgeInsets.all(8),
                          decoration: pw.BoxDecoration(
                            border: pw.Border.all(color: borderColor, width: 0.7),
                            borderRadius: pw.BorderRadius.circular(4),
                          ),
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text('MASUK POOL (CHECK-IN)', style: boldStyle),
                              pw.SizedBox(height: 5),
                              pw.Text('Jam / KM : ____:____ / ____________ km', style: baseStyle),
                              pw.SizedBox(height: 3),
                              pw.Text('BBM      : [ ] E  [ ] 1/4  [ ] 1/2  [ ] 3/4  [ ] F', style: baseStyle),
                              pw.SizedBox(height: 8),
                              pw.Text('Paraf Security : _____________________', style: baseStyle),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            pw.SizedBox(height: 12),

            // Footer Jejak Approval & Metadata Cetak
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('Jejak Persetujuan Sistem:', style: boldStyle),
                      if (payload.approvals.isEmpty)
                        pw.Text(
                          'Disetujui via Direct / Emergency Override',
                          style: mutedStyle,
                        )
                      else
                        for (var i = 0; i < payload.approvals.length; i++)
                          pw.Text(
                            '${i + 1}. ${payload.approvals[i].stepLabel}: ${payload.approvals[i].approverName} - ${payload.approvals[i].decision}'
                            '${payload.approvals[i].decidedAt != null ? " (${_fmtDateTime(payload.approvals[i].decidedAt)})" : ""}',
                            style: mutedStyle,
                          ),
                      if (payload.booking.overrideReason.isNotEmpty)
                        pw.Text(
                          'Catatan Override: ${payload.booking.overrideReason}',
                          style: mutedStyle,
                        ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Dicetak: ${_fmtDateTime(payload.printedAt)}',
                      style: mutedStyle,
                    ),
                    pw.Text(
                      'Oleh: ${payload.printedByName}',
                      style: mutedStyle,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
    }

    return doc.save();
  }

  static pw.Widget _kvRow(
    String label,
    String value,
    pw.TextStyle labelStyle,
    pw.TextStyle valueStyle,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(width: 78, child: pw.Text(label, style: labelStyle)),
          pw.Text(': ', style: labelStyle),
          pw.Expanded(child: pw.Text(value, style: valueStyle)),
        ],
      ),
    );
  }
}
