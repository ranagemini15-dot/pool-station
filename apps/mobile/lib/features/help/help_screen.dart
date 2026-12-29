import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/state/session_provider.dart';
import '../../core/theme/app_tokens.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_status_chip.dart';
import 'help_content.dart';

enum _HelpSection { guide, status, faq, contact }

class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key});

  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _HelpSection _section = _HelpSection.guide;
  AppRole? _selectedRole;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  MobileRoleGuide _resolveGuide(AppRole role) {
    return kMobileRoleGuides.firstWhere(
      (g) => g.role == role,
      orElse: () => kMobileRoleGuides.first,
    );
  }

  Future<void> _copyContact(String label, String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTokens.primary,
        content: Text('Info kontak "$label" disalin: $value'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final activeRole = _selectedRole ?? session.role;
    final canBrowseAllRoles = session.role == AppRole.adminGa ||
        session.role == AppRole.superAdmin ||
        session.activeRoles.length > 1;
    final guide = _resolveGuide(activeRole);
    final q = _query.trim().toLowerCase();

    return Scaffold(
      backgroundColor: AppTokens.background,
      appBar: AppBar(
        backgroundColor: AppTokens.primary,
        foregroundColor: AppTokens.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Pusat Bantuan & Panduan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTokens.surface,
              ),
            ),
            Text(
              'SOP v2.8 · MEL · Offline · FAQ Lapangan',
              style: TextStyle(
                fontSize: 11,
                color: AppTokens.surface,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Container(
            color: AppTokens.primary,
            padding: const EdgeInsets.fromLTRB(
              AppTokens.s4,
              0,
              AppTokens.s4,
              AppTokens.s3,
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(fontSize: 13, color: AppTokens.textPrimary),
              decoration: InputDecoration(
                hintText: 'Cari panduan, MEL, offline, QR, GPS...',
                hintStyle: const TextStyle(
                  fontSize: 13,
                  color: AppTokens.textMuted,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: AppTokens.textMuted,
                ),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppTokens.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s3,
                  vertical: AppTokens.s2,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppTokens.rSm),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.s4,
              vertical: AppTokens.s2,
            ),
            decoration: const BoxDecoration(
              color: AppTokens.surface,
              border: Border(bottom: BorderSide(color: AppTokens.border)),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _SectionChip(
                    label: 'Panduan Cepat',
                    selected: _section == _HelpSection.guide,
                    onTap: () => setState(() => _section = _HelpSection.guide),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  _SectionChip(
                    label: 'Arti Status',
                    selected: _section == _HelpSection.status,
                    onTap: () => setState(() => _section = _HelpSection.status),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  _SectionChip(
                    label: 'FAQ Lapangan',
                    selected: _section == _HelpSection.faq,
                    onTap: () => setState(() => _section = _HelpSection.faq),
                  ),
                  const SizedBox(width: AppTokens.s2),
                  _SectionChip(
                    label: 'Kontak GA',
                    selected: _section == _HelpSection.contact,
                    onTap: () => setState(() => _section = _HelpSection.contact),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppTokens.s4),
              children: [
                if (_section == _HelpSection.guide)
                  ..._buildGuideSection(
                    sessionRole: session.role,
                    activeRole: activeRole,
                    canBrowseAllRoles: canBrowseAllRoles,
                    guide: guide,
                    q: q,
                  ),
                if (_section == _HelpSection.status) ..._buildStatusSection(q),
                if (_section == _HelpSection.faq) ..._buildFaqSection(q),
                if (_section == _HelpSection.contact) ..._buildContactSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildGuideSection({
    required AppRole sessionRole,
    required AppRole activeRole,
    required bool canBrowseAllRoles,
    required MobileRoleGuide guide,
    required String q,
  }) {
    final filtered = q.isEmpty
        ? guide.guides
        : guide.guides.where((g) {
            final inHead = g.title.toLowerCase().contains(q) ||
                g.summary.toLowerCase().contains(q);
            final inSteps = g.steps.any((s) =>
                s.title.toLowerCase().contains(q) ||
                s.detail.toLowerCase().contains(q) ||
                (s.tip?.toLowerCase().contains(q) ?? false));
            return inHead || inSteps;
          }).toList();

    return [
      if (canBrowseAllRoles) ...[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final g in kMobileRoleGuides) ...[
                ChoiceChip(
                  label: Text(
                    g.role == sessionRole
                        ? '${g.shortLabel} (Anda)'
                        : g.shortLabel,
                    style: const TextStyle(fontSize: 12),
                  ),
                  selected: g.role == activeRole,
                  onSelected: (_) => setState(() => _selectedRole = g.role),
                ),
                const SizedBox(width: AppTokens.s2),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s3),
      ],
      AppCard(
        color: AppTokens.primarySoft,
        borderColor: AppTokens.primary.withValues(alpha: 0.25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.badge_outlined,
                  size: 18,
                  color: AppTokens.primary,
                ),
                const SizedBox(width: AppTokens.s2),
                Expanded(
                  child: Text(
                    guide.title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.s1),
            Text(
              guide.tabsSummary,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppTokens.textSecondary,
              ),
            ),
            const SizedBox(height: AppTokens.s2),
            Text(
              guide.summary,
              style: const TextStyle(
                fontSize: 12,
                color: AppTokens.textPrimary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppTokens.s3),
      if (filtered.isEmpty)
        const AppCard(
          child: Text(
            'Tidak ada panduan yang cocok dengan kata kunci pencarian.',
            style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
          ),
        )
      else
        for (int i = 0; i < filtered.length; i++) ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              initiallyExpanded: q.isNotEmpty || i == 0,
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s4,
                vertical: AppTokens.s1,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                0,
                AppTokens.s4,
                AppTokens.s4,
              ),
              title: Text(
                filtered[i].title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTokens.textPrimary,
                ),
              ),
              subtitle: Text(
                filtered[i].summary,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTokens.textSecondary,
                ),
              ),
              children: [
                for (final step in filtered[i].steps)
                  Padding(
                    padding: const EdgeInsets.only(top: AppTokens.s2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: AppTokens.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${step.step}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTokens.primary,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const SizedBox(width: AppTokens.s3),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                step.title,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTokens.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                step.detail,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTokens.textSecondary,
                                  height: 1.35,
                                ),
                              ),
                              if (step.tip != null) ...[
                                const SizedBox(height: AppTokens.s1),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppTokens.s2,
                                    vertical: AppTokens.s1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTokens.primarySoft,
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.rSm,
                                    ),
                                  ),
                                  child: Text(
                                    'Catatan: ${step.tip}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: AppTokens.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s3),
        ],
    ];
  }

  List<Widget> _buildStatusSection(String q) {
    final items = q.isEmpty
        ? kMobileStatusLegends
        : kMobileStatusLegends
            .where((s) =>
                s.status.toLowerCase().contains(q) ||
                s.group.toLowerCase().contains(q) ||
                s.meaning.toLowerCase().contains(q) ||
                s.action.toLowerCase().contains(q))
            .toList();

    return [
      const Padding(
        padding: EdgeInsets.only(bottom: AppTokens.s3),
        child: Text(
          'Warna status seragam di Web & Mobile sesuai DESIGN.md v2.7 & SOP v2.8.',
          style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
        ),
      ),
      if (items.isEmpty)
        const AppCard(
          child: Text(
            'Tidak ada status yang cocok dengan pencarian.',
            style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
          ),
        )
      else
        for (final item in items) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AppStatusChip(status: item.status),
                    const SizedBox(width: AppTokens.s2),
                    Text(
                      item.group,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppTokens.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s2),
                Text(
                  item.meaning,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTokens.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  item.action,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTokens.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s2),
        ],
    ];
  }

  List<Widget> _buildFaqSection(String q) {
    final items = q.isEmpty
        ? kMobileFaqItems
        : kMobileFaqItems
            .where((f) =>
                f.question.toLowerCase().contains(q) ||
                f.answer.toLowerCase().contains(q) ||
                f.category.toLowerCase().contains(q))
            .toList();

    return [
      if (items.isEmpty)
        const AppCard(
          child: Text(
            'Tidak ada FAQ yang cocok dengan pencarian.',
            style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
          ),
        )
      else
        for (final faq in items) ...[
          AppCard(
            padding: EdgeInsets.zero,
            child: ExpansionTile(
              initiallyExpanded: q.isNotEmpty,
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: const EdgeInsets.symmetric(
                horizontal: AppTokens.s4,
                vertical: AppTokens.s1,
              ),
              childrenPadding: const EdgeInsets.fromLTRB(
                AppTokens.s4,
                0,
                AppTokens.s4,
                AppTokens.s4,
              ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    faq.category.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.primary,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    faq.question,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppTokens.textPrimary,
                    ),
                  ),
                ],
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    faq.answer,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTokens.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s2),
        ],
    ];
  }

  List<Widget> _buildContactSection() {
    return [
      const Padding(
        padding: EdgeInsets.only(bottom: AppTokens.s3),
        child: Text(
          'Hubungi tim terkait sesuai kebutuhan operasional Anda. Sertakan Kode Booking atau NIK untuk penanganan lebih cepat.',
          style: TextStyle(fontSize: 12, color: AppTokens.textSecondary),
        ),
      ),
      for (final c in kSupportContacts) ...[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppTokens.primarySoft,
                      borderRadius: BorderRadius.circular(AppTokens.rSm),
                    ),
                    child: const Icon(
                      Icons.support_agent_rounded,
                      color: AppTokens.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: AppTokens.s3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.team,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTokens.textPrimary,
                          ),
                        ),
                        Text(
                          c.hours,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTokens.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.s2),
              Text(
                c.scope,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTokens.textSecondary,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: AppTokens.s3),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _copyContact(c.team, c.contactValue),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: Text(
                    'Salin: ${c.contactValue}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s3),
      ],
    ];
  }
}

class _SectionChip extends StatelessWidget {
  const _SectionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? AppTokens.primary : AppTokens.textSecondary,
        ),
      ),
      selected: selected,
      selectedColor: AppTokens.primarySoft,
      backgroundColor: AppTokens.subtle,
      side: BorderSide(
        color: selected ? AppTokens.primary : AppTokens.border,
      ),
      showCheckmark: false,
      onSelected: (_) => onTap(),
    );
  }
}
