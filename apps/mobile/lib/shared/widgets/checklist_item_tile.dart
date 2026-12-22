import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_tokens.dart';

class ChecklistItemTile extends StatelessWidget {
  const ChecklistItemTile({
    super.key,
    required this.label,
    required this.code,
    required this.value,
    required this.isRequired,
    required this.onChanged,
  });

  final String label;
  final String code;
  final bool value;
  final bool isRequired;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: AppTokens.s2),
      dense: true,
      value: value,
      activeColor: AppTokens.available,
      onChanged: (v) => onChanged(v ?? false),
      title: Text(
        isRequired ? '$label *' : label,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: AppTokens.textPrimary,
        ),
      ),
      subtitle: Text(
        code,
        style: const TextStyle(fontSize: 11, color: AppTokens.textSecondary),
      ),
      controlAffinity: ListTileControlAffinity.leading,
    );
  }
}
