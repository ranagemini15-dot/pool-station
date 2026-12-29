import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/pool_station_api.dart';
import '../state/session_provider.dart';

const String kPushChannelUrgent = 'pool_station_urgent';
const String kPushChannelGeneral = 'pool_station_general';

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

/// Handler pesan FCM saat aplikasi berada di background atau terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (_) {
    // Abaikan bila Firebase belum dikonfigurasi
  }
}

class PushNotificationState {
  const PushNotificationState({
    this.initialized = false,
    this.fcmReady = false,
    this.fcmToken,
    this.registeredUserId,
    this.pendingRoute,
    this.pendingRoutePulse = 0,
  });

  final bool initialized;
  final bool fcmReady;
  final String? fcmToken;
  final String? registeredUserId;
  final String? pendingRoute;
  final int pendingRoutePulse;

  PushNotificationState copyWith({
    bool? initialized,
    bool? fcmReady,
    String? fcmToken,
    String? registeredUserId,
    bool clearRegisteredUser = false,
    String? pendingRoute,
    int? pendingRoutePulse,
  }) {
    return PushNotificationState(
      initialized: initialized ?? this.initialized,
      fcmReady: fcmReady ?? this.fcmReady,
      fcmToken: fcmToken ?? this.fcmToken,
      registeredUserId: clearRegisteredUser
          ? null
          : (registeredUserId ?? this.registeredUserId),
      pendingRoute: pendingRoute ?? this.pendingRoute,
      pendingRoutePulse: pendingRoutePulse ?? this.pendingRoutePulse,
    );
  }
}

/// Menangani inisialisasi Android Local Notification (aktif langsung)
/// dan Firebase Cloud Messaging (aktif otomatis begitu `google-services.json` tersedia).
class PushNotificationNotifier extends Notifier<PushNotificationState> {
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;
  bool _bootstrapping = false;
  int _notifSeq = 1000;

  @override
  PushNotificationState build() {
    ref.onDispose(() {
      _tokenRefreshSub?.cancel();
      _onMessageSub?.cancel();
      _onOpenedSub?.cancel();
    });

    final session = ref.watch(sessionProvider);
    Future.microtask(() async {
      await _ensureInitialized();
      if (session.isAuthenticated &&
          session.userId.isNotEmpty &&
          state.fcmReady &&
          state.fcmToken != null &&
          state.registeredUserId != session.userId) {
        await _registerTokenWithBackend(session.userId, state.fcmToken!);
      }
    });

    return const PushNotificationState();
  }

  Future<void> _ensureInitialized() async {
    if (state.initialized || _bootstrapping) return;
    _bootstrapping = true;

    try {
      await _initLocalNotifications();
    } catch (_) {
      // Tetap lanjutkan bila platform tidak mendukung local notifications
    }

    bool fcmReady = false;
    String? token;

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      try {
        await Firebase.initializeApp();
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );
        final messaging = FirebaseMessaging.instance;
        await messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        token = await messaging.getToken();
        fcmReady = token != null && token.isNotEmpty;

        _tokenRefreshSub?.cancel();
        _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
          state = state.copyWith(fcmToken: newToken, fcmReady: true);
          final sess = ref.read(sessionProvider);
          if (sess.isAuthenticated && sess.userId.isNotEmpty) {
            unawaited(_registerTokenWithBackend(sess.userId, newToken));
          }
        });

        _onMessageSub?.cancel();
        _onMessageSub = FirebaseMessaging.onMessage.listen((msg) {
          final title =
              msg.notification?.title ?? msg.data['title']?.toString() ?? '';
          final body =
              msg.notification?.body ?? msg.data['body']?.toString() ?? '';
          final channel = msg.data['channel_id']?.toString() ?? '';
          final route = msg.data['route']?.toString();
          if (title.isNotEmpty || body.isNotEmpty) {
            unawaited(
              showLocalNotification(
                title: title.isEmpty ? 'Pool Station' : title,
                body: body,
                urgent: channel == kPushChannelUrgent,
                route: route,
              ),
            );
          }
        });

        _onOpenedSub?.cancel();
        _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((msg) {
          final route = msg.data['route']?.toString();
          if (route != null && route.startsWith('/')) {
            state = state.copyWith(
              pendingRoute: route,
              pendingRoutePulse: state.pendingRoutePulse + 1,
            );
          }
        });

        final initial = await messaging.getInitialMessage();
        final initRoute = initial?.data['route']?.toString();
        if (initRoute != null && initRoute.startsWith('/')) {
          state = state.copyWith(
            pendingRoute: initRoute,
            pendingRoutePulse: state.pendingRoutePulse + 1,
          );
        }
      } catch (_) {
        // google-services.json belum tersedia — Local Notification tetap aktif 100%
        fcmReady = false;
      }
    }

    state = state.copyWith(
      initialized: true,
      fcmReady: fcmReady,
      fcmToken: token,
    );
    _bootstrapping = false;

    final currentSession = ref.read(sessionProvider);
    if (fcmReady &&
        token != null &&
        currentSession.isAuthenticated &&
        currentSession.userId.isNotEmpty) {
      await _registerTokenWithBackend(currentSession.userId, token);
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (resp) {
        final route = resp.payload?.trim();
        if (route != null && route.startsWith('/')) {
          state = state.copyWith(
            pendingRoute: route,
            pendingRoutePulse: state.pendingRoutePulse + 1,
          );
        }
      },
    );

    if (!kIsWeb && Platform.isAndroid) {
      final androidPlugin =
          _localNotifications.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        await androidPlugin.requestNotificationsPermission();
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            kPushChannelUrgent,
            'Alert Darurat & Operasional',
            description:
                'MEL NO_GO, Banding Supir, GPS mati, kunci terlambat, dan penugasan darurat.',
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            kPushChannelGeneral,
            'Tugas & Persetujuan Pool Station',
            description:
                'Penugasan baru, permintaan approval, dan pembaruan status booking.',
            importance: Importance.high,
            playSound: true,
          ),
        );
      }
    }
  }

  Future<void> _registerTokenWithBackend(String userId, String token) async {
    try {
      await ref.read(poolStationApiProvider).registerPushDevice(
            fcmToken: token,
            platform: Platform.isIOS ? 'IOS' : 'ANDROID',
            deviceName: Platform.isIOS
                ? 'Pool Station iOS'
                : 'Pool Station Android',
            appVersion: '1.0.0',
          );
      state = state.copyWith(registeredUserId: userId);
    } catch (_) {
      // Coba ulang otomatis pada refresh berikutnya
    }
  }

  /// Tampilkan notifikasi sistem Android (dipakai oleh FCM foreground & polling in-app).
  Future<void> showLocalNotification({
    required String title,
    required String body,
    bool urgent = false,
    String? route,
  }) async {
    try {
      if (!state.initialized) {
        await _initLocalNotifications();
      }
      final channelId = urgent ? kPushChannelUrgent : kPushChannelGeneral;
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          urgent
              ? 'Alert Darurat & Operasional'
              : 'Tugas & Persetujuan Pool Station',
          importance: urgent ? Importance.max : Importance.high,
          priority: urgent ? Priority.max : Priority.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      _notifSeq++;
      await _localNotifications.show(
        _notifSeq,
        title,
        body,
        details,
        payload: route,
      );
    } catch (_) {
      // Best effort
    }
  }

  /// Nonaktifkan token FCM perangkat ini di server saat pengguna logout.
  Future<void> unregisterOnLogout() async {
    final token = state.fcmToken;
    if (token != null && token.isNotEmpty) {
      try {
        await ref.read(poolStationApiProvider).unregisterPushDevice(token);
      } catch (_) {}
    }
    state = state.copyWith(clearRegisteredUser: true);
  }
}

final pushNotificationProvider =
    NotifierProvider<PushNotificationNotifier, PushNotificationState>(
  PushNotificationNotifier.new,
);
