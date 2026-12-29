import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/sop_workflow_models.dart';
import '../network/pool_station_api.dart';
import '../state/session_provider.dart';
import 'push_notification_service.dart';

class DriverNotificationState {
  const DriverNotificationState({
    this.unreadCount = 0,
    this.pendingAckCount = 0,
    this.items = const [],
    this.loading = false,
    this.newAlertPulse = 0,
    this.latestAlertTitle,
    this.latestAlertBody,
  });

  final int unreadCount;
  final int pendingAckCount;
  final List<DriverNotificationModel> items;
  final bool loading;
  final int newAlertPulse;
  final String? latestAlertTitle;
  final String? latestAlertBody;

  DriverNotificationState copyWith({
    int? unreadCount,
    int? pendingAckCount,
    List<DriverNotificationModel>? items,
    bool? loading,
    int? newAlertPulse,
    String? latestAlertTitle,
    String? latestAlertBody,
  }) {
    return DriverNotificationState(
      unreadCount: unreadCount ?? this.unreadCount,
      pendingAckCount: pendingAckCount ?? this.pendingAckCount,
      items: items ?? this.items,
      loading: loading ?? this.loading,
      newAlertPulse: newAlertPulse ?? this.newAlertPulse,
      latestAlertTitle: latestAlertTitle ?? this.latestAlertTitle,
      latestAlertBody: latestAlertBody ?? this.latestAlertBody,
    );
  }
}

class DriverNotificationNotifier extends Notifier<DriverNotificationState> {
  Timer? _timer;
  final Set<String> _seenAckNotifIds = <String>{};
  bool _initialized = false;

  @override
  DriverNotificationState build() {
    ref.onDispose(() {
      _timer?.cancel();
      _timer = null;
    });

    final session = ref.watch(sessionProvider);
    _timer?.cancel();
    if (session.role == AppRole.driver || session.role == AppRole.adminGa) {
      Future.microtask(refreshNow);
      _timer = Timer.periodic(const Duration(seconds: 25), (_) {
        refreshNow();
      });
    }
    return const DriverNotificationState();
  }

  Future<void> refreshNow() async {
    try {
      final feed =
          await ref.read(poolStationApiProvider).getDriverNotifications();
      DriverNotificationModel? freshAck;
      for (final n in feed.items) {
        if (n.requiresAck && !n.isRead && !_seenAckNotifIds.contains(n.id)) {
          _seenAckNotifIds.add(n.id);
          if (_initialized) {
            freshAck ??= n;
          }
        }
      }
      _initialized = true;

      if (freshAck != null) {
        await HapticFeedback.heavyImpact();
        await ref.read(pushNotificationProvider.notifier).showLocalNotification(
              title: freshAck.title,
              body: freshAck.body,
              urgent: freshAck.isEmergency,
              route: '/driver',
            );
      }

      state = state.copyWith(
        unreadCount: feed.unreadCount,
        pendingAckCount: feed.pendingAckCount,
        items: feed.items,
        loading: false,
        newAlertPulse:
            freshAck != null ? state.newAlertPulse + 1 : state.newAlertPulse,
        latestAlertTitle: freshAck?.title,
        latestAlertBody: freshAck?.body,
      );
    } catch (_) {
      state = state.copyWith(loading: false);
    }
  }

  Future<void> markRead(String notificationId) async {
    try {
      await ref
          .read(poolStationApiProvider)
          .markDriverNotificationRead(notificationId);
      await refreshNow();
    } catch (_) {
      // ignore transient error
    }
  }

  Future<void> markAllRead() async {
    try {
      await ref.read(poolStationApiProvider).markAllDriverNotificationsRead();
      await refreshNow();
    } catch (_) {
      // ignore transient error
    }
  }
}

final driverNotificationProvider =
    NotifierProvider<DriverNotificationNotifier, DriverNotificationState>(
  DriverNotificationNotifier.new,
);
