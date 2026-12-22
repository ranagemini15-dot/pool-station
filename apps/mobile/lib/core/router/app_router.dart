import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/approval/approval_screen.dart';
import '../../features/booking/booking_form_screen.dart';
import '../../features/booking/vehicles_screen.dart';
import '../../features/driver/driver_tasks_screen.dart';
import '../../features/handover/handover_screen.dart';
import '../../features/incident/incident_screen.dart';
import '../state/session_provider.dart';
import '../theme/app_tokens.dart';

class RoleTabItem {
  const RoleTabItem({
    required this.route,
    required this.label,
    required this.icon,
  });

  final String route;
  final String label;
  final IconData icon;
}

List<RoleTabItem> tabsForRole(AppRole role) {
  switch (role) {
    case AppRole.user:
      return const [
        RoleTabItem(
          route: '/vehicles',
          label: 'Armada',
          icon: Icons.directions_car_outlined,
        ),
        RoleTabItem(
          route: '/handover',
          label: 'QR Pool',
          icon: Icons.qr_code_scanner_rounded,
        ),
        RoleTabItem(
          route: '/incident',
          label: 'Insiden',
          icon: Icons.report_problem_outlined,
        ),
      ];
    case AppRole.driver:
      return const [
        RoleTabItem(
          route: '/driver',
          label: 'Tugas',
          icon: Icons.assignment_outlined,
        ),
        RoleTabItem(
          route: '/handover',
          label: 'Check-In/Out',
          icon: Icons.qr_code_scanner_rounded,
        ),
        RoleTabItem(
          route: '/incident',
          label: 'Insiden',
          icon: Icons.report_problem_outlined,
        ),
      ];
    case AppRole.security:
      return const [
        RoleTabItem(
          route: '/handover',
          label: 'Gate QR',
          icon: Icons.qr_code_scanner_rounded,
        ),
        RoleTabItem(
          route: '/vehicles',
          label: 'Armada',
          icon: Icons.directions_car_outlined,
        ),
      ];
    case AppRole.approver:
      return const [
        RoleTabItem(
          route: '/approval',
          label: 'Approval',
          icon: Icons.verified_outlined,
        ),
        RoleTabItem(
          route: '/vehicles',
          label: 'Armada',
          icon: Icons.directions_car_outlined,
        ),
      ];
    case AppRole.adminGa:
      return const [
        RoleTabItem(
          route: '/vehicles',
          label: 'Armada',
          icon: Icons.directions_car_outlined,
        ),
        RoleTabItem(
          route: '/approval',
          label: 'Approval',
          icon: Icons.verified_outlined,
        ),
        RoleTabItem(
          route: '/handover',
          label: 'QR Pool',
          icon: Icons.qr_code_scanner_rounded,
        ),
        RoleTabItem(
          route: '/incident',
          label: 'Insiden',
          icon: Icons.report_problem_outlined,
        ),
      ];
  }
}

String homeRouteForRole(AppRole role) => tabsForRole(role).first.route;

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
            builder: (_, _) => const ApprovalScreen(),
          ),
          GoRoute(
            path: '/handover',
            builder: (_, state) => HandoverScreen(
              initialBookingId: state.uri.queryParameters['bookingId'],
            ),
          ),
          GoRoute(
            path: '/driver',
            builder: (_, _) => const DriverTasksScreen(),
          ),
          GoRoute(
            path: '/incident',
            builder: (_, _) => const IncidentScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/booking/new',
        builder: (_, state) => BookingFormScreen(
          initialVehicleId: state.uri.queryParameters['vehicleId'],
        ),
      ),
    ],
  );
});

class RoleShellScaffold extends ConsumerWidget {
  const RoleShellScaffold({
    super.key,
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  void _showRoleSwitcher(BuildContext context, WidgetRef ref) {
    final current = ref.read(sessionProvider);
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppTokens.rLg),
        ),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppTokens.s4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Ganti Role (Mode Development)',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppTokens.s2),
                for (final role in AppRole.values)
                  ListTile(
                    leading: Icon(
                      role == current.role
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: role == current.role
                          ? AppTokens.primary
                          : AppTokens.textSecondary,
                    ),
                    title: Text(role.displayName),
                    subtitle: Text(
                      '${kSeedSessions[role]!.fullName} · ${role.apiValue}',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onTap: () {
                      ref.read(sessionProvider.notifier).switchRole(role);
                      Navigator.of(ctx).pop();
                      context.go(homeRouteForRole(role));
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final tabs = tabsForRole(session.role);
    var selectedIdx = tabs.indexWhere((t) => location.startsWith(t.route));
    if (selectedIdx < 0) selectedIdx = 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pool Station',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              '${session.fullName} · ${session.role.apiValue}',
              style: const TextStyle(
                fontSize: 11,
                color: AppTokens.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppTokens.s2),
            child: ActionChip(
              avatar: const Icon(Icons.switch_account_rounded, size: 16),
              label: Text(
                session.role.apiValue,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () => _showRoleSwitcher(context, ref),
            ),
          ),
        ],
      ),
      body: child,
      floatingActionButton: (session.role == AppRole.user ||
              session.role == AppRole.adminGa) &&
              location == '/vehicles'
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/booking/new'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Booking'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIdx,
        onDestinationSelected: (idx) => context.go(tabs[idx].route),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(icon: Icon(tab.icon), label: tab.label),
        ],
      ),
    );
  }
}
