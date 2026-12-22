import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/models.dart';
import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';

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

    setState(() => _submitting = true);
    try {
      final lat = double.tryParse(_latCtrl.text.trim());
      final lon = double.tryParse(_lonCtrl.text.trim());
      await ref.read(poolStationApiProvider).createIncident(
            CreateIncidentPayload(
              vehicleId: _vehicleId!,
              incidentType: _incidentType,
              chronology: _chronoCtrl.text.trim(),
              occurredAt: formatRfc3339Local(DateTime.now()),
              location: (lat != null && lon != null)
                  ? GpsPointPayload(latitude: lat, longitude: lon)
                  : null,
            ),
          );
      if (!mounted) return;
      _chronoCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppTokens.available,
          content: Text('Laporan insiden berhasil dikirim ke Admin GA.'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTokens.overdue,
          content: Text(e.toString()),
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.s4),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Lapor Insiden / Kerusakan',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppTokens.s3),
                DropdownButtonFormField<String>(
                  key: ValueKey('inc_$_vehicleId'),
                  initialValue: _vehicleId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Kendaraan'),
                  items: _vehicles
                      .map(
                        (v) => DropdownMenuItem(
                          value: v.id,
                          child: Text('${v.plateNumber} — ${v.model}'),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => _vehicleId = val),
                ),
                const SizedBox(height: AppTokens.s3),
                DropdownButtonFormField<String>(
                  initialValue: _incidentType,
                  decoration: const InputDecoration(labelText: 'Jenis Insiden'),
                  items: const [
                    DropdownMenuItem(value: 'ACCIDENT', child: Text('Kecelakaan')),
                    DropdownMenuItem(value: 'BREAKDOWN', child: Text('Mogok')),
                    DropdownMenuItem(value: 'DAMAGE', child: Text('Kerusakan')),
                    DropdownMenuItem(value: 'THEFT', child: Text('Kehilangan')),
                  ],
                  onChanged: (val) =>
                      setState(() => _incidentType = val ?? 'DAMAGE'),
                ),
                const SizedBox(height: AppTokens.s3),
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
                        decoration: const InputDecoration(labelText: 'Latitude'),
                      ),
                    ),
                    const SizedBox(width: AppTokens.s2),
                    Expanded(
                      child: TextFormField(
                        controller: _lonCtrl,
                        decoration: const InputDecoration(labelText: 'Longitude'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s4),
                FilledButton.icon(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTokens.overdue,
                  ),
                  icon: const Icon(Icons.report_problem_rounded),
                  label: Text(
                    _submitting ? 'Mengirim...' : 'Kirim Laporan Insiden',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
