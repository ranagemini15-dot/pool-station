import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/sync/offline_sync_service.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_confirm_dialog.dart';

class _IncidentOption {
  const _IncidentOption(this.code, this.label, this.icon);

  final String code;
  final String label;
  final IconData icon;
}

const List<_IncidentOption> _incidentOptions = [
  _IncidentOption('ACCIDENT', 'Kecelakaan', Icons.car_crash_outlined),
  _IncidentOption('BREAKDOWN', 'Mogok', Icons.build_circle_outlined),
  _IncidentOption('DAMAGE', 'Kerusakan', Icons.report_problem_outlined),
  _IncidentOption('THEFT', 'Kehilangan', Icons.gpp_maybe_outlined),
];

class IncidentScreen extends ConsumerStatefulWidget {
  const IncidentScreen({super.key});

  @override
  ConsumerState<IncidentScreen> createState() => _IncidentScreenState();
}

class _IncidentScreenState extends ConsumerState<IncidentScreen> {
  final _formKey = GlobalKey<FormState>();
  List<VehicleModel> _vehicles = const [];
  String? _vehicleId;
  String _incidentType = 'DAMAGE';
  final _chronoCtrl = TextEditingController();
  final _latCtrl = TextEditingController(text: '-6.9175');
  final _lonCtrl = TextEditingController(text: '107.6191');
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  @override
  void dispose() {
    _chronoCtrl.dispose();
    _latCtrl.dispose();
    _lonCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadVehicles() async {
    try {
      final list = await ref.read(poolStationApiProvider).getVehicles();
      if (!mounted) return;
      setState(() {
        _vehicles = list;
        _vehicleId = list.firstOrNull?.id;
      });
    } catch (_) {
      // Keep screen usable; error shown on submit if still empty.
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_vehicleId == null) return;

    final txId = const Uuid().v4();
    final lat = double.tryParse(_latCtrl.text.trim());
    final lon = double.tryParse(_lonCtrl.text.trim());
    final payload = CreateIncidentPayload(
      vehicleId: _vehicleId!,
      incidentType: _incidentType,
      chronology: _chronoCtrl.text.trim(),
      occurredAt: formatRfc3339Local(DateTime.now()),
      location: (lat != null && lon != null)
          ? GpsPointPayload(latitude: lat, longitude: lon)
          : null,
    );

    setState(() => _submitting = true);
    try {
      await ref.read(poolStationApiProvider).createIncident(
            payload,
            idempotencyKey: txId,
          );
      if (!mounted) return;
      _chronoCtrl.clear();
      await AppConfirmDialog.show(
        context,
        title: 'Laporan Terkirim',
        description:
            'Laporan insiden ($_incidentType) telah diteruskan ke Admin GA dan tercatat di sistem.',
        confirmLabel: 'OK',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isNetworkError) {
        await ref.read(offlineSyncProvider.notifier).enqueueTransaction(
              clientTxId: txId,
              actionType: 'INCIDENT_REPORT',
              endpoint: '/incidents',
              payload: Map<String, dynamic>.from(payload.toJson()),
            );
        _chronoCtrl.clear();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTokens.maintenance,
            content: Text(
              'Tersimpan Offline — akan disinkronkan otomatis saat sinyal kembali.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppTokens.overdue,
            content: Text(e.toString()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeVehicleId =
        _vehicles.any((v) => v.id == _vehicleId) ? _vehicleId : null;

    return Form(
      key: _formKey,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          // MedServ Teal Strip + Overlapping Intro Card
          Stack(
            children: [
              Container(
                height: 44,
                width: double.infinity,
                color: AppTokens.primary,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.s4,
                  AppTokens.s2,
                  AppTokens.s4,
                  0,
                ),
                child: AppCard(
                  elevated: true,
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppTokens.overdueSoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.report_problem_outlined,
                          color: AppTokens.overdue,
                        ),
                      ),
                      const SizedBox(width: AppTokens.s3),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Lapor Insiden / Kerusakan',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppTokens.textPrimary,
                              ),
                            ),
                            Text(
                              'Otomatis masuk antrean tindak lanjut Admin GA.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          Padding(
            padding: const EdgeInsets.all(AppTokens.s4),
            child: AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey('inc_$safeVehicleId'),
                    initialValue: safeVehicleId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Kendaraan'),
                    items: _vehicles
                        .map(
                          (v) => DropdownMenuItem(
                            value: v.id,
                            child: Text(
                              '${v.plateNumber} — ${v.model}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) => setState(() => _vehicleId = val),
                  ),
                  const SizedBox(height: AppTokens.s4),
                  const Text(
                    'Jenis Insiden',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTokens.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppTokens.s2),
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    childAspectRatio: 2.7,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    children: [
                      for (final opt in _incidentOptions)
                        Material(
                          color: _incidentType == opt.code
                              ? AppTokens.declineSoft
                              : AppTokens.subtle,
                          borderRadius: BorderRadius.circular(AppTokens.rSm),
                          child: InkWell(
                            onTap: () =>
                                setState(() => _incidentType = opt.code),
                            borderRadius: BorderRadius.circular(AppTokens.rSm),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppTokens.s3,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  AppTokens.rSm,
                                ),
                                border: Border.all(
                                  color: _incidentType == opt.code
                                      ? AppTokens.decline
                                      : AppTokens.border,
                                  width: _incidentType == opt.code ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    opt.icon,
                                    size: 18,
                                    color: _incidentType == opt.code
                                        ? AppTokens.decline
                                        : AppTokens.textMuted,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      opt.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: _incidentType == opt.code
                                            ? AppTokens.decline
                                            : AppTokens.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s4),
                  TextFormField(
                    controller: _chronoCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Kronologi Singkat',
                      hintText: 'Jelaskan lokasi, waktu, dan kerusakan unit...',
                    ),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: AppTokens.s3),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _latCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Latitude',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppTokens.s2),
                      Expanded(
                        child: TextFormField(
                          controller: _lonCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                            signed: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Longitude',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.s4),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTokens.overdue,
                      foregroundColor: AppTokens.surface,
                    ),
                    icon: const Icon(Icons.report_problem_rounded, size: 18),
                    label: Text(
                      _submitting ? 'Mengirim...' : 'Kirim Laporan Insiden',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
