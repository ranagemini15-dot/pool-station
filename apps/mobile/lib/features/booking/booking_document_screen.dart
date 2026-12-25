import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../../core/models/booking_print_payload_model.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';
import 'pdf/booking_document_pdf.dart';

class BookingDocumentScreen extends ConsumerStatefulWidget {
  const BookingDocumentScreen({
    super.key,
    required this.bookingId,
    this.initialDocType = 'SURAT_JALAN',
  });

  final String bookingId;
  final String initialDocType;

  @override
  ConsumerState<BookingDocumentScreen> createState() =>
      _BookingDocumentScreenState();
}

class _BookingDocumentScreenState extends ConsumerState<BookingDocumentScreen> {
  late String _docType;
  DocumentPaperMode _paperMode = DocumentPaperMode.a4;
  bool _loading = true;
  bool _exporting = false;
  String? _errorMsg;
  BookingPrintPayloadModel? _payload;

  @override
  void initState() {
    super.initState();
    _docType = _normalizeType(widget.initialDocType);
    _paperMode = _docType == 'GATE_PASS'
        ? DocumentPaperMode.thermal80
        : DocumentPaperMode.a4;
    _loadPayload();
  }

  String _normalizeType(String raw) {
    final u = raw.trim().toUpperCase();
    if (u == 'GATE_PASS' || u == 'WAIVER' || u == 'SURAT_JALAN') return u;
    return 'SURAT_JALAN';
  }

  Future<void> _loadPayload() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final data = await ref
          .read(poolStationApiProvider)
          .getBookingDocumentPayload(widget.bookingId, type: _docType);
      if (!mounted) return;
      setState(() {
        _payload = data;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _payload = null;
        _errorMsg = e.toString();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _payload = null;
        _errorMsg = 'Gagal memuat dokumen: $e';
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _switchDocType(String nextType) {
    if (_docType == nextType) return;
    setState(() {
      _docType = nextType;
      _paperMode = nextType == 'GATE_PASS'
          ? DocumentPaperMode.thermal80
          : DocumentPaperMode.a4;
    });
    _loadPayload();
  }

  Future<void> _printOrSavePdf() async {
    final data = _payload;
    if (data == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final fileName = BookingDocumentPdfBuilder.suggestedFileName(data);
      await Printing.layoutPdf(
        name: fileName,
        format: BookingDocumentPdfBuilder.pageFormatFor(_paperMode),
        onLayout: (_) => BookingDocumentPdfBuilder.buildBytes(
          data,
          paperMode: _paperMode,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.overdue,
          content: Text('Gagal menyiapkan cetak PDF: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _sharePdf() async {
    final data = _payload;
    if (data == null || _exporting) return;
    setState(() => _exporting = true);
    try {
      final bytes = await BookingDocumentPdfBuilder.buildBytes(
        data,
        paperMode: _paperMode,
      );
      final fileName = BookingDocumentPdfBuilder.suggestedFileName(data);
      await Printing.sharePdf(bytes: bytes, filename: fileName);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.overdue,
          content: Text('Gagal membagikan file PDF: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _fmtDateTime(DateTime? dt) {
    if (dt == null) return '-';
    return DateFormat('dd MMM yyyy, HH:mm').format(dt.toLocal());
  }

  String _docTitle(String type) {
    switch (type) {
      case 'GATE_PASS':
        return 'Slip Gate Pass Security';
      case 'WAIVER':
        return 'Surat Pernyataan (Waiver)';
      default:
        return 'Surat Jalan Kendaraan';
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _payload;
    final qrBytes = data?.qrImageBytes;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _docTitle(_docType),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Bagikan PDF',
            onPressed: data == null || _exporting ? null : _sharePdf,
            icon: const Icon(Icons.share_rounded),
          ),
          IconButton(
            tooltip: 'Cetak / Simpan PDF',
            onPressed: data == null || _exporting ? null : _printOrSavePdf,
            icon: const Icon(Icons.print_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: AppTokens.primary,
        onRefresh: _loadPayload,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppTokens.s4),
          children: [
            // Switcher Jenis Dokumen & Ukuran Kertas
            AppCard(
              padding: const EdgeInsets.all(AppTokens.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Jenis Dokumen Resmi',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Surat Jalan'),
                        selected: _docType == 'SURAT_JALAN',
                        onSelected: (_) => _switchDocType('SURAT_JALAN'),
                      ),
                      ChoiceChip(
                        label: const Text('Gate Pass'),
                        selected: _docType == 'GATE_PASS',
                        onSelected: (_) => _switchDocType('GATE_PASS'),
                      ),
                      if (data == null || data.allowWaiver)
                        ChoiceChip(
                          label: const Text('Waiver Fisik'),
                          selected: _docType == 'WAIVER',
                          onSelected: (_) => _switchDocType('WAIVER'),
                        ),
                    ],
                  ),
                  if (_docType == 'GATE_PASS') ...[
                    const SizedBox(height: AppTokens.s3),
                    const Divider(),
                    const SizedBox(height: AppTokens.s2),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Ukuran Kertas PDF',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTokens.textSecondary,
                            ),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Thermal 80mm'),
                          selected: _paperMode == DocumentPaperMode.thermal80,
                          onSelected: (_) => setState(
                            () => _paperMode = DocumentPaperMode.thermal80,
                          ),
                        ),
                        const SizedBox(width: 6),
                        ChoiceChip(
                          label: const Text('A4'),
                          selected: _paperMode == DocumentPaperMode.a4,
                          onSelected: (_) =>
                              setState(() => _paperMode = DocumentPaperMode.a4),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: AppTokens.s4),

            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 64),
                child: Center(
                  child: CircularProgressIndicator(color: AppTokens.primary),
                ),
              )
            else if (_errorMsg != null || data == null)
              AppCard(
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: AppTokens.overdueSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.error_outline_rounded,
                        color: AppTokens.overdue,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    const Text(
                      'Dokumen Belum Dapat Dimuat',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s1),
                    Text(
                      _errorMsg ?? 'Data dokumen tidak tersedia.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    OutlinedButton.icon(
                      onPressed: _loadPayload,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              )
            else ...[
              // Kartu Pratinjau Dokumen Resmi
              AppCard(
                elevated: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                data.tenant.name.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${data.tenant.poolName} · GA: ${data.tenant.emergencyPhone}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppTokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AppStatusChip(status: data.booking.status),
                      ],
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.s3,
                        vertical: AppTokens.s2,
                      ),
                      decoration: BoxDecoration(
                        color: AppTokens.primarySoft,
                        borderRadius: BorderRadius.circular(AppTokens.rSm),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _docTitle(data.documentType).toUpperCase(),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: AppTokens.primary,
                            ),
                          ),
                          Text(
                            data.documentNumber,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (qrBytes != null) ...[
                      const SizedBox(height: AppTokens.s4),
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(AppTokens.s3),
                          decoration: BoxDecoration(
                            color: AppTokens.surface,
                            borderRadius: BorderRadius.circular(AppTokens.rMd),
                            border: Border.all(color: AppTokens.border),
                          ),
                          child: Column(
                            children: [
                              Image.memory(
                                qrBytes,
                                width: 156,
                                height: 156,
                                fit: BoxFit.contain,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                data.qrVerifyToken,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const Text(
                                'Tunjukkan QR ini ke Pos Security',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppTokens.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppTokens.s3),
                      child: Divider(),
                    ),

                    _PreviewRow(
                      label: 'Plat Nomor',
                      value: data.vehicle.plateNumber,
                      highlight: true,
                    ),
                    _PreviewRow(
                      label: 'Unit Armada',
                      value:
                          '${data.vehicle.brandModel} (${data.vehicle.ownershipType})',
                    ),
                    _PreviewRow(
                      label: 'Kode Booking',
                      value:
                          '${data.booking.bookingCode} · ${data.booking.tripPurpose}',
                    ),
                    _PreviewRow(
                      label: 'Jadwal',
                      value:
                          '${_fmtDateTime(data.booking.startTime)}\ns/d ${_fmtDateTime(data.booking.endTime)}',
                    ),
                    _PreviewRow(
                      label: 'Tujuan',
                      value:
                          '${data.booking.destination} (${data.booking.passengerCount} org)',
                    ),
                    _PreviewRow(
                      label: 'Pemohon',
                      value:
                          '${data.booking.requesterName} (${data.booking.requesterDepartment})',
                    ),
                    _PreviewRow(
                      label: 'Pengemudi',
                      value:
                          '${data.driver.fullName} · ${data.driver.driverMode}\nSIM: ${data.driver.simNumberMasked}',
                    ),
                    if (data.vehicle.fleetCardNo != null)
                      _PreviewRow(
                        label: 'Kartu E-Toll',
                        value: data.vehicle.fleetCardNo!,
                      ),

                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: AppTokens.s3),
                      child: Divider(),
                    ),

                    const Text(
                      'Jejak Persetujuan Sistem',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (data.approvals.isEmpty)
                      const Text(
                        'Disetujui via Direct / Emergency Override',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppTokens.textSecondary,
                        ),
                      )
                    else
                      for (var i = 0; i < data.approvals.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 2),
                          child: Text(
                            '${i + 1}. ${data.approvals[i].stepLabel}: ${data.approvals[i].approverName} (${data.approvals[i].decision})',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTokens.textSecondary,
                            ),
                          ),
                        ),
                    const SizedBox(height: AppTokens.s2),
                    Text(
                      'Dicetak: ${_fmtDateTime(data.printedAt)} · ${data.printedByName} (tercatat di Audit Log)',
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppTokens.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 84),
            ],
          ],
        ),
      ),
      bottomNavigationBar: data == null
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s3,
                  AppTokens.s4,
                  AppTokens.s3,
                ),
                decoration: const BoxDecoration(
                  color: AppTokens.surface,
                  border: Border(top: BorderSide(color: AppTokens.border)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _exporting ? null : _sharePdf,
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: const Text('Bagikan PDF'),
                      ),
                    ),
                    const SizedBox(width: AppTokens.s3),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _exporting ? null : _printOrSavePdf,
                        icon: _exporting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTokens.surface,
                                ),
                              )
                            : const Icon(Icons.picture_as_pdf_rounded, size: 18),
                        label: Text(
                          _exporting ? 'Membuat PDF...' : 'Cetak / PDF',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppTokens.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: highlight ? 15 : 12,
                fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
                color: highlight ? AppTokens.primary : AppTokens.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
