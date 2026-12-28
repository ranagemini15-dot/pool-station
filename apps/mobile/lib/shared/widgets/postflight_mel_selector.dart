import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

const List<String> kPostflightQuickChips = [
  'Rem Perlu Dicek',
  'Oli Terasa Kasar',
  'Ban/Tekanan',
  'AC/Kabin',
  'Lampu/Wiper',
  'Bunyi Kaki-Kaki',
];

/// Pemilih status MEL eksplisit (`GO` / `GO_WITH_DEFECT` / `NO_GO`) beserta
/// quick chips teknis yang otomatis mengisi catatan Post-Flight.
class PostflightMelSelector extends StatelessWidget {
  const PostflightMelSelector({
    super.key,
    required this.selectedStatus,
    required this.onStatusChanged,
    required this.notesController,
    required this.onNotesChanged,
    this.disabled = false,
  });

  final String selectedStatus;
  final ValueChanged<String> onStatusChanged;
  final TextEditingController notesController;
  final VoidCallback onNotesChanged;
  final bool disabled;

  void _toggleQuickChip(String chipText) {
    final current = notesController.text.trim();
    if (current.contains(chipText)) {
      return;
    }
    final next = current.isEmpty ? chipText : '$current; $chipText';
    notesController.text = next;
    notesController.selection = TextSelection.fromPosition(
      TextPosition(offset: next.length),
    );
    onNotesChanged();
    if (selectedStatus == 'GO') {
      onStatusChanged('GO_WITH_DEFECT');
    }
  }

  @override
  Widget build(BuildContext context) {
    const options = <({
      String value,
      String title,
      String desc,
      IconData icon,
      Color fg,
      Color bg,
    })>[
      (
        value: 'GO',
        title: 'GO — Layak Jalan',
        desc: 'Unit siap langsung digunakan kembali.',
        icon: Icons.check_circle_outline_rounded,
        fg: AppTokens.available,
        bg: AppTokens.availableSoft,
      ),
      (
        value: 'GO_WITH_DEFECT',
        title: 'GO + Defect — Ada Catatan',
        desc: 'Unit tetap tersedia, tiket temuan dibuat otomatis.',
        icon: Icons.report_problem_outlined,
        fg: AppTokens.maintenance,
        bg: AppTokens.dueSoonSoft,
      ),
      (
        value: 'NO_GO',
        title: 'NO GO — Tidak Layak Jalan',
        desc: 'Unit dikunci ke Maintenance & tiket KRITIS dibuat otomatis.',
        icon: Icons.block_rounded,
        fg: AppTokens.overdue,
        bg: AppTokens.overdueSoft,
      ),
    ];

    final currentNotes = notesController.text;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Status Kelaikan Unit Pasca-Trip (MEL) *',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppTokens.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        for (final opt in options) ...[
          Builder(
            builder: (_) {
              final active = selectedStatus == opt.value;
              return InkWell(
                borderRadius: BorderRadius.circular(AppTokens.rSm),
                onTap: disabled ? null : () => onStatusChanged(opt.value),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTokens.s3,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: active ? opt.bg : AppTokens.surface,
                    borderRadius: BorderRadius.circular(AppTokens.rSm),
                    border: Border.all(
                      color: active ? opt.fg : AppTokens.border,
                      width: active ? 1.6 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        opt.icon,
                        size: 20,
                        color: active ? opt.fg : AppTokens.textMuted,
                      ),
                      const SizedBox(width: AppTokens.s2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opt.title,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: active ? opt.fg : AppTokens.textPrimary,
                              ),
                            ),
                            Text(
                              opt.desc,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppTokens.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        active
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        size: 18,
                        color: active ? opt.fg : AppTokens.textMuted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
        const SizedBox(height: 4),
        const Text(
          'Chip Cepat Catatan Teknis:',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppTokens.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final chip in kPostflightQuickChips)
              ActionChip(
                label: Text(
                  chip,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: currentNotes.contains(chip)
                        ? AppTokens.primary
                        : AppTokens.textSecondary,
                  ),
                ),
                backgroundColor: currentNotes.contains(chip)
                    ? AppTokens.primarySoft
                    : AppTokens.surface,
                side: BorderSide(
                  color: currentNotes.contains(chip)
                      ? AppTokens.primary
                      : AppTokens.border,
                ),
                onPressed: disabled ? null : () => _toggleQuickChip(chip),
              ),
          ],
        ),
      ],
    );
  }
}
