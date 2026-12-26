import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/services/active_trip_service.dart';
import 'core/sync/offline_sync_service.dart';
import 'core/theme/app_tokens.dart';

void main() {
  runApp(const ProviderScope(child: PoolStationApp()));
}

class PoolStationApp extends ConsumerWidget {
  const PoolStationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // Pulihkan sesi & timer perjalanan aktif (multi-jam / multi-hari) segera saat app dibuka kembali.
    ref.watch(activeTripProvider.select((s) => s.hydrated));
    // Aktifkan listener konektivitas & auto-sync SQLite offline queue sejak startup.
    ref.watch(offlineSyncProvider.select((s) => s.isOnline));
    return MaterialApp.router(
      title: 'Pool Station',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
