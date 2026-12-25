import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_error.dart';
import '../../core/network/pool_station_api.dart';
import '../../core/state/session_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';

const List<(String, String, String)> _kDemoMobileAccounts = [
  ('Supir Asep', 'EMP-006', 'DRIVER'),
  ('Security Dadan', 'EMP-004', 'SECURITY'),
  ('Approver Dewi', 'EMP-003', 'APPROVER'),
  ('Admin GA Budi', 'EMP-002', 'ADMIN_GA'),
  ('Super Admin Rana', 'EMP-001', 'SUPER_ADMIN'),
  ('Karyawan Siti', 'EMP-005', 'USER'),
];

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  bool _showDemo = true;
  String? _errorMsg;

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit([String? overrideId, String? overridePw]) async {
    final idVal = (overrideId ?? _identifierCtrl.text).trim();
    final pwVal = overridePw ?? _passwordCtrl.text;

    if (overrideId == null && !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() {
      _submitting = true;
      _errorMsg = null;
    });

    try {
      final res = await ref.read(poolStationApiProvider).login(
            identifier: idVal,
            password: pwVal,
          );
      await ref.read(sessionProvider.notifier).loginSuccess(res);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMsg = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMsg =
            'Tidak dapat terhubung ke server API. Periksa alamat server dan koneksi Anda.',
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTokens.background,
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            // MedServ Deep Teal Brand Hero
            Stack(
              children: [
                Container(
                  height: 180,
                  width: double.infinity,
                  color: AppTokens.primary,
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.s5,
                    AppTokens.s6,
                    AppTokens.s5,
                    AppTokens.s6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppTokens.primaryHover,
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                        ),
                        child: const Icon(
                          Icons.directions_car_filled_rounded,
                          color: AppTokens.surface,
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: AppTokens.s3),
                      const Text(
                        'Pool Station Mobile',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppTokens.surface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Masuk dengan Email atau NIK karyawan (emp_mstr).',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTokens.primarySoft,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.s4,
                    148,
                    AppTokens.s4,
                    AppTokens.s4,
                  ),
                  child: AppCard(
                    elevated: true,
                    padding: const EdgeInsets.all(AppTokens.s5),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Login Akun',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppTokens.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Menu otomatis menyesuaikan role & RBAC Anda.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTokens.textSecondary,
                            ),
                          ),
                          const SizedBox(height: AppTokens.s4),
                          if (_errorMsg != null) ...[
                            Container(
                              padding: const EdgeInsets.all(AppTokens.s3),
                              margin:
                                  const EdgeInsets.only(bottom: AppTokens.s3),
                              decoration: BoxDecoration(
                                color: AppTokens.overdueSoft,
                                borderRadius:
                                    BorderRadius.circular(AppTokens.rSm),
                                border: Border.all(color: AppTokens.overdue),
                              ),
                              child: Text(
                                _errorMsg!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTokens.overdue,
                                ),
                              ),
                            ),
                          ],
                          TextFormField(
                            controller: _identifierCtrl,
                            enabled: !_submitting,
                            keyboardType: TextInputType.emailAddress,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Email atau NIK Karyawan',
                              hintText: 'Contoh: EMP-006 atau email kantor',
                              prefixIcon: Icon(Icons.badge_outlined, size: 20),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Email atau NIK wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: AppTokens.s3),
                          TextFormField(
                            controller: _passwordCtrl,
                            enabled: !_submitting,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              labelText: 'Password',
                              hintText: 'Masukkan password',
                              prefixIcon:
                                  const Icon(Icons.lock_outline_rounded, size: 20),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                            validator: (v) => (v == null || v.isEmpty)
                                ? 'Password wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: AppTokens.s2),
                          const Text(
                            'Login pertama kali? Gunakan NIK Anda atau password awal poolstation123.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTokens.textMuted,
                            ),
                          ),
                          const SizedBox(height: AppTokens.s4),
                          FilledButton.icon(
                            onPressed: _submitting ? null : _submit,
                            icon: _submitting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppTokens.surface,
                                    ),
                                  )
                                : const Icon(Icons.login_rounded, size: 18),
                            label: Text(
                              _submitting ? 'Memverifikasi...' : 'Masuk',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Quick Dev Demo Accounts
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.s4),
              child: AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      onTap: () => setState(() => _showDemo = !_showDemo),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppTokens.s4,
                          vertical: AppTokens.s3,
                        ),
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Akun Uji Cepat (6 Role RBAC)',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                            ),
                            Icon(
                              _showDemo
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: AppTokens.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_showDemo) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.all(AppTokens.s3),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final acc in _kDemoMobileAccounts)
                              ActionChip(
                                backgroundColor: AppTokens.subtle,
                                side: const BorderSide(color: AppTokens.border),
                                label: Text(
                                  '${acc.$1} (${acc.$3})',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppTokens.textPrimary,
                                  ),
                                ),
                                onPressed: _submitting
                                    ? null
                                    : () {
                                        _identifierCtrl.text = acc.$2;
                                        _passwordCtrl.text = 'poolstation123';
                                        _submit(acc.$2, 'poolstation123');
                                      },
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppTokens.s6),
          ],
        ),
      ),
    );
  }
}
