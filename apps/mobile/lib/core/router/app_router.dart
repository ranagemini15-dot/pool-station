import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/approval/approval_screen.dart';
import '../../features/booking/booking_document_screen.dart';
import '../../features/booking/booking_form_screen.dart';
import '../../features/booking/vehicles_screen.dart';
import '../../features/driver/driver_tasks_screen.dart';
import '../../features/handover/handover_screen.dart';
import '../../features/incident/incident_screen.dart';
import '../../features/opname/opname_screen.dart';
import '../network/api_error.dart';
import '../network/pool_station_api.dart';
import '../state/session_provider.dart';
import '../theme/app_tokens.dart';

class RoleTabItem {
  const RoleTabItem({
    required this.route,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.anyPermissions,
  });

  final String route;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final List<String> anyPermissions;
}

const RoleTabItem _tabVehicles = RoleTabItem(
  route: '/vehicles',
  label: 'Armada',
  icon: Icons.directions_car_outlined,
  selectedIcon: Icons.directions_car_rounded,
  anyPermissions: ['dashboard:view', 'board:view', 'booking:view', 'fleet:view'],
);

const RoleTabItem _tabApproval = RoleTabItem(
  route: '/approval',
  label: 'Approval',
  icon: Icons.verified_outlined,
  selectedIcon: Icons.verified_rounded,
  anyPermissions: ['booking:approve', 'booking:dispatch', 'booking:override'],
);

const RoleTabItem _tabHandover = RoleTabItem(
  route: '/handover',
  label: 'QR Pool',
  icon: Icons.qr_code_scanner_outlined,
  selectedIcon: Icons.qr_code_scanner_rounded,
  anyPermissions: ['handover:view', 'handover:execute'],
);

const RoleTabItem _tabHandoverDriver = RoleTabItem(
  route: '/handover',
  label: 'Check-In/Out',
  icon: Icons.qr_code_scanner_outlined,
  selectedIcon: Icons.qr_code_scanner_rounded,
  anyPermissions: ['handover:view', 'handover:execute'],
);

const RoleTabItem _tabHandoverSecurity = RoleTabItem(
  route: '/handover',
  label: 'Gate QR',
  icon: Icons.qr_code_scanner_outlined,
  selectedIcon: Icons.qr_code_scanner_rounded,
  anyPermissions: ['handover:view', 'handover:execute'],
);

const RoleTabItem _tabOpname = RoleTabItem(
  route: '/opname',
  label: 'Opname QR',
  icon: Icons.fact_check_outlined,
  selectedIcon: Icons.fact_check_rounded,
  anyPermissions: ['opname:view', 'opname:execute', 'asset:view'],
);

const RoleTabItem _tabDriver = RoleTabItem(
  route: '/driver',
  label: 'Tugas',
  icon: Icons.assignment_outlined,
  selectedIcon: Icons.assignment_rounded,
  anyPermissions: ['driver:view'],
);

const RoleTabItem _tabIncident = RoleTabItem(
  route: '/incident',
  label: 'Insiden',
  icon: Icons.report_problem_outlined,
  selectedIcon: Icons.report_problem_rounded,
  anyPermissions: ['incident:report', 'incident:view'],
);

List<RoleTabItem> tabsForRole(AppRole role) {
  switch (role) {
    case AppRole.superAdmin:
    case AppRole.adminGa:
      return const [
        _tabVehicles,
        _tabApproval,
        _tabHandover,
        _tabOpname,
        _tabIncident,
      ];
    case AppRole.approver:
      return const [_tabApproval, _tabVehicles, _tabOpname];
    case AppRole.security:
      return const [_tabHandoverSecurity, _tabOpname, _tabVehicles];
    case AppRole.driver:
      return const [_tabDriver, _tabHandoverDriver, _tabIncident];
    case AppRole.user:
      return const [_tabVehicles, _tabIncident];
  }
}

/// Filter tab dinamis mengikuti izin efektif (/auth/me) termasuk Extra Allow / Explicit Deny.
List<RoleTabItem> tabsForSession(UserSession session) {
  final base = tabsForRole(session.role);
  final visible = base
      .where((tab) => session.hasAnyPermission(tab.anyPermissions))
      .toList();

  final hasHandoverTab = visible.any((t) => t.route == '/handover');
  if (!hasHandoverTab &&
      session.hasAnyPermission(const ['handover:view', 'handover:execute']) &&
      visible.length < 5) {
    visible.insert(visible.isNotEmpty ? 1 : 0, _tabHandover);
  }

  final hasOpnameTab = visible.any((t) => t.route == '/opname');
  if (!hasOpnameTab &&
      session.hasAnyPermission(const ['opname:execute', 'opname:view']) &&
      visible.length < 5) {
    visible.add(_tabOpname);
  }

  return visible.isNotEmpty ? visible : <RoleTabItem>[base.first];
}

String homeRouteForRole(AppRole role) => tabsForRole(role).first.route;

String homeRouteForSession(UserSession session) =>
    tabsForSession(session).first.route;

String _initialsOf(String name) {
  final parts =
      name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (parts.isEmpty) return 'PS';
  if (parts.length == 1) {
    return parts.first
        .substring(0, parts.first.length >= 2 ? 2 : 1)
        .toUpperCase();
  }
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/vehicles',
    routes: [
      ShellRoute(
        builder: (context, state, child) {
          return RoleShellScaffold(
            location: state.uri.path,
            child: child,
          );
        },
        routes: [
          GoRoute(
            path: '/vehicles',
            builder: (_, _) => const VehiclesScreen(),
          ),
          GoRoute(
            path: '/approval',
            builder: (_, _) => const _PermissionGuard(
              anyPermissions: [
                'booking:approve',
                'booking:dispatch',
                'booking:override',
              ],
              child: ApprovalScreen(),
            ),
          ),
          GoRoute(
            path: '/handover',
            builder: (_, state) => _PermissionGuard(
              anyPermissions: const ['handover:view', 'handover:execute'],
              child: HandoverScreen(
                initialBookingId: state.uri.queryParameters['bookingId'],
              ),
            ),
          ),
          GoRoute(
            path: '/opname',
            builder: (_, _) => const _PermissionGuard(
              anyPermissions: ['opname:view', 'opname:execute', 'asset:view'],
              child: OpnameScreen(),
            ),
          ),
          GoRoute(
            path: '/driver',
            builder: (_, _) => const _PermissionGuard(
              anyPermissions: ['driver:view'],
              child: DriverTasksScreen(),
            ),
          ),
          GoRoute(
            path: '/incident',
            builder: (_, _) => const _PermissionGuard(
              anyPermissions: ['incident:report', 'incident:view'],
              child: IncidentScreen(),
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/bookings/:id/document',
        builder: (_, state) => _PermissionGuard(
          anyPermissions: const [
            'booking:view',
            'handover:view',
            'handover:execute',
            'driver:view',
          ],
          standaloneScaffold: true,
          child: BookingDocumentScreen(
            bookingId: state.pathParameters['id'] ?? '',
            initialDocType: state.uri.queryParameters['type'] ?? 'SURAT_JALAN',
          ),
        ),
      ),      GoRoute(
        path: '/booking/new',
        builder: (_, state) => _PermissionGuard(
          anyPermissions: const ['booking:create'],
          standaloneScaffold: true,
          child: BookingFormScreen(
            initialVehicleId: state.uri.queryParameters['vehicleId'],
          ),
        ),
      ),
    ],
  );
});

class RoleShellScaffold extends ConsumerStatefulWidget {
  const RoleShellScaffold({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  @override
  ConsumerState<RoleShellScaffold> createState() => _RoleShellScaffoldState();
}

class _RoleShellScaffoldState extends ConsumerState<RoleShellScaffold> {
  bool _syncingAuth = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncAuthMe();
    });
  }

  Future<void> _syncAuthMe() async {
    if (!mounted || _syncingAuth) return;
    setState(() => _syncingAuth = true);
    try {
      final me = await ref.read(poolStationApiProvider).getAuthMe();
      if (!mounted) return;
      ref.read(sessionProvider.notifier).applyAuthMe(me);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'TOKEN_STALE') {
        ref.read(sessionProvider.notifier).setAccessToken(null);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: AppTokens.dueSoon,
            content: Text(
              'Hak akses berubah di server (TOKEN_STALE). Token sesi di-reset.',
            ),
          ),
        );
      }
      ref.read(sessionProvider.notifier).markFallback();
    } catch (_) {
      if (!mounted) return;
      ref.read(sessionProvider.notifier).markFallback();
    } finally {
      if (mounted) setState(() => _syncingAuth = false);
    }
  }

  void _showRoleSwitcher(BuildContext context) {
    final current = ref.read(sessionProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.rLg),
        ),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.s4,
              AppTokens.s3,
              AppTokens.s4,
              AppTokens.s4,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppTokens.s3),
                    decoration: BoxDecoration(
                      color: AppTokens.border,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Ganti Role (RBAC 3.5D + EAM)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.textPrimary,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _syncAuthMe();
                      },
                      icon: const Icon(Icons.sync_rounded, size: 16),
                      label: const Text(
                        'Sync',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: AppTokens.s3),
                  padding: const EdgeInsets.all(AppTokens.s3),
                  decoration: BoxDecoration(
                    color: AppTokens.primarySoft,
                    borderRadius: BorderRadius.circular(AppTokens.rSm),
                    border: Border.all(
                      color: AppTokens.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    current.isSyncedFromBackend
                        ? 'Sumber: /auth/me  v${current.permVersion}  ${current.effectivePermissions?.length ?? 0} izin aktif'
                            '${current.deniedPermissions.isNotEmpty ? " (${current.deniedPermissions.length} deny)" : ""}'
                            '${current.activeDelegationsCount > 0 ? "  ${current.activeDelegationsCount} Plt" : ""}'
                        : 'Sumber: fallback statis  perm_version v${current.permVersion} (API /auth/me belum terhubung)',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTokens.primary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                for (final role in AppRole.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.s2),
                    child: Material(
                      color: role == current.role
                          ? AppTokens.primarySoft
                          : AppTokens.subtle,
                      borderRadius: BorderRadius.circular(AppTokens.rMd),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppTokens.rMd),
                          side: BorderSide(
                            color: role == current.role
                                ? AppTokens.primary.withValues(alpha: 0.45)
                                : AppTokens.border,
                          ),
                        ),
                        leading: CircleAvatar(
                          radius: 17,
                          backgroundColor: role == current.role
                              ? AppTokens.primary
                              : AppTokens.surface,
                          child: Text(
                            _initialsOf(kSeedSessions[role]!.fullName),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: role == current.role
                                  ? AppTokens.surface
                                  : AppTokens.primary,
                            ),
                          ),
                        ),
                        title: Text(
                          role.displayName,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: role == current.role
                                ? AppTokens.primary
                                : AppTokens.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          '${kSeedSessions[role]!.fullName}  ${role.apiValue}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTokens.textSecondary,
                          ),
                        ),
                        trailing: Icon(
                          role == current.role
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: role == current.role
                              ? AppTokens.primary
                              : AppTokens.textMuted,
                        ),
                        onTap: () {
                          ref.read(sessionProvider.notifier).switchRole(role);
                          final target = homeRouteForSession(
                            ref.read(sessionProvider),
                          );
                          Navigator.of(ctx).pop();
                          context.go(target);
                          _syncAuthMe();
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final tabs = tabsForSession(session);
    var selectedIdx = tabs.indexWhere((t) => widget.location.startsWith(t.route));
    if (selectedIdx < 0) selectedIdx = 0;

    final canCreateBooking = session.hasPermission('booking:create');

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        backgroundColor: AppTokens.primary,
        foregroundColor: AppTokens.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: AppTokens.s4,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Halo, ${session.fullName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTokens.surface,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _syncingAuth
                        ? AppTokens.surface.withValues(alpha: 0.6)
                        : session.isSyncedFromBackend
                            ? AppTokens.available
                            : AppTokens.dueSoon,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${session.role.displayName}  v${session.permVersion}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppTokens.surface.withValues(alpha: 0.85),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          _HeaderIconButton(
            icon: Icons.notifications_none_rounded,
            tooltip: 'Notifikasi operasional',
            onPressed: () {
              if (session.hasAnyPermission(
                const ['booking:approve', 'booking:dispatch'],
              )) {
                context.go('/approval');
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: AppTokens.primary,
                    content: Text(
                      'Tidak ada notifikasi darurat baru saat ini.',
                    ),
                  ),
                );
              }
            },
          ),
          const SizedBox(width: AppTokens.s2),
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.s3),
            child: _HeaderIconButton(
              icon: Icons.switch_account_rounded,
              tooltip: 'Ganti role (${session.role.apiValue})',
              onPressed: () => _showRoleSwitcher(context),
            ),
          ),
        ],
      ),
      body: widget.child,
      floatingActionButton: canCreateBooking && widget.location == '/vehicles'
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/booking/new'),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Booking',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : null,
      bottomNavigationBar: tabs.length >= 2
          ? DecoratedBox(
              decoration: const BoxDecoration(
                color: AppTokens.surface,
                border: Border(top: BorderSide(color: AppTokens.border)),
              ),
              child: NavigationBar(
                selectedIndex: selectedIdx,
                onDestinationSelected: (idx) => context.go(tabs[idx].route),
                destinations: [
                  for (final tab in tabs)
                    NavigationDestination(
                      icon: Icon(tab.icon),
                      selectedIcon: Icon(tab.selectedIcon),
                      label: tab.label,
                    ),
                ],
              ),
            )
          : null,
    );
  }
}

class _PermissionGuard extends ConsumerWidget {
  const _PermissionGuard({
    required this.anyPermissions,
    required this.child,
    this.standaloneScaffold = false,
  });

  final List<String> anyPermissions;
  final Widget child;
  final bool standaloneScaffold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.hasAnyPermission(anyPermissions)) {
      return child;
    }

    final body = Center(
      child: Padding(
        padding: const EdgeInsets.all(AppTokens.s5),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          decoration: BoxDecoration(
            color: AppTokens.surface,
            borderRadius: BorderRadius.circular(AppTokens.rLg),
            border: Border.all(color: AppTokens.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                color: AppTokens.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s4,
                  vertical: AppTokens.s3,
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      color: AppTokens.surface,
                      size: 20,
                    ),
                    SizedBox(width: AppTokens.s2),
                    Text(
                      '403  Akses Terbatas',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTokens.surface,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppTokens.s5),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: const BoxDecoration(
                        color: AppTokens.overdueSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        color: AppTokens.overdue,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s3),
                    Text(
                      'Role aktif (${session.activeRoles.join(", ")}) tidak memiliki izin untuk membuka layar ini.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTokens.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.s3,
                        vertical: AppTokens.s1,
                      ),
                      decoration: BoxDecoration(
                        color: AppTokens.primarySoft,
                        borderRadius: BorderRadius.circular(AppTokens.rSm),
                      ),
                      child: Text(
                        anyPermissions.join(' | '),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTokens.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppTokens.s2),
                    Text(
                      '${session.isSyncedFromBackend ? "/auth/me" : "fallback statis"}  perm_version v${session.permVersion}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTokens.textMuted,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: AppTokens.s4),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => context.go(homeRouteForSession(session)),
                        child: const Text('Kembali ke Beranda'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (standaloneScaffold) {
      return Scaffold(
        appBar: AppBar(title: const Text('Akses Ditolak')),
        body: body,
      );
    }
    return body;
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: AppTokens.surface.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppTokens.rSm),
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 20, color: AppTokens.surface),
      ),
    );
  }
}
