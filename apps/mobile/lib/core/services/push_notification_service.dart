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

String _maskToken(String token) {
  final t = token.trim();
  if (t.length <= 16) return 'len=${t.length}';
  return '${t.substring(0, 8)}...${t.substring(t.length - 6)} (len=${t.length})';
}

/// Handler pesan FCM saat aplikasi berada di background atau terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } on FirebaseException catch (e) {
    if (e.code != 'duplicate-app') {
      debugPrint('[Push][BG] Firebase init error: ${e.code} ${e.message}');
    }
  } catch (e) {
    debugPrint('[Push][BG] Firebase init error: $e');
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
  Future<void>? _initFuture;
  bool _registering = false;
  int _notifSeq = 1000;

  @override
  PushNotificationState build() {
    ref.onDispose(() {
      _tokenRefreshSub?.cancel();
      _onMessageSub?.cancel();
      _onOpenedSub?.cancel();
    });

    // Gunakan ref.listen (BUKAN ref.watch) agar state & listener FCM tidak
    // di-reset setiap sesi berubah (hidrasi JWT / auth/me / login / logout).
    ref.listen<UserSession>(sessionProvider, (prev, next) {
      if (!next.isAuthenticated && (prev?.isAuthenticated ?? false)) {
        if (state.registeredUserId != null) {
          state = state.copyWith(clearRegisteredUser: true);
        }
        return;
      }
      if (next.isAuthenticated &&
          next.userId.isNotEmpty &&
          (next.accessToken ?? '').isNotEmpty &&
          state.registeredUserId != next.userId) {
        unawaited(_syncCurrentSession());
      }
    });

    Future.microtask(() => _syncCurrentSession());
    return const PushNotificationState();
  }

  Future<void> _ensureInitialized() {
    if (state.initialized && _initFuture != null) {
      return _initFuture!;
    }
    _initFuture ??= _doInitialize();
    return _initFuture!;
  }

  Future<void> _doInitialize() async {
    debugPrint('[Push] Initializing notifications...');
    try {
      await _initLocalNotifications();
      debugPrint('[Push] Local notifications ready');
    } catch (e) {
      debugPrint('[Push] Local notifications init skipped/failed: $e');
    }

    bool fcmReady = false;
    String? token;

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      bool firebaseInitialized = false;
      try {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
          debugPrint('[Push] Firebase.initializeApp() completed');
        } else {
          debugPrint('[Push] Firebase already initialized (apps=${Firebase.apps.length})');
        }
        firebaseInitialized = true;
      } on FirebaseException catch (e) {
        if (e.code == 'duplicate-app') {
          debugPrint('[Push] Firebase duplicate-app ignored; continuing');
          firebaseInitialized = true;
        } else {
          debugPrint('[Push] Firebase init failed: ${e.code} ${e.message}');
        }
      } catch (e) {
        debugPrint('[Push] Firebase init unavailable: $e');
      }

      if (firebaseInitialized) {
        try {
          FirebaseMessaging.onBackgroundMessage(
            firebaseMessagingBackgroundHandler,
          );
          final messaging = FirebaseMessaging.instance;
          final settings = await messaging.requestPermission(
            alert: true,
            badge: true,
            sound: true,
          );
          debugPrint('[Push] Permission status: ${settings.authorizationStatus.name}');

          token = await messaging.getToken();
          fcmReady = token != null && token.isNotEmpty;
          if (fcmReady) {
            debugPrint('[Push] FCM token acquired: ${_maskToken(token)}');
          } else {
            debugPrint('[Push] FCM token returned null/empty');
          }

          await _tokenRefreshSub?.cancel();
          _tokenRefreshSub = messaging.onTokenRefresh.listen((newToken) {
            debugPrint('[Push] FCM token refreshed: ${_maskToken(newToken)}');
            state = state.copyWith(fcmToken: newToken, fcmReady: true);
            final sess = ref.read(sessionProvider);
            if (sess.isAuthenticated &&
                sess.userId.isNotEmpty &&
                (sess.accessToken ?? '').isNotEmpty) {
              unawaited(_registerTokenWithBackend(sess.userId, newToken));
            }
          });

          await _onMessageSub?.cancel();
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

          await _onOpenedSub?.cancel();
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
        } catch (e) {
          debugPrint('[Push] FCM setup failed: $e');
          fcmReady = Firebase.apps.isNotEmpty && (token?.isNotEmpty ?? false);
        }
      }
    }

    state = state.copyWith(
      initialized: true,
      fcmReady: fcmReady,
      fcmToken: token,
    );
  }

  Future<void> _syncCurrentSession() async {
    await _ensureInitialized();

    final sess = ref.read(sessionProvider);
    if (!sess.isAuthenticated ||
        sess.userId.isEmpty ||
        (sess.accessToken ?? '').isEmpty) {
      debugPrint('[Push] Skip register: session not authenticated');
      return;
    }

    String? token = state.fcmToken;
    if ((token == null || token.isEmpty) &&
        !kIsWeb &&
        (Platform.isAndroid || Platform.isIOS) &&
        Firebase.apps.isNotEmpty) {
      try {
        token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty) {
          debugPrint('[Push] FCM token fetched on retry: ${_maskToken(token)}');
          state = state.copyWith(fcmToken: token, fcmReady: true);
        } else {
          debugPrint('[Push] FCM token still null/empty on retry');
        }
      } catch (e) {
        debugPrint('[Push] FCM getToken retry failed: $e');
      }
    }

    if (token != null &&
        token.isNotEmpty &&
        state.registeredUserId != sess.userId) {
      await _registerTokenWithBackend(sess.userId, token);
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
    if (_registering) return;
    _registering = true;
    try {
      await ref.read(poolStationApiProvider).registerPushDevice(
            fcmToken: token,
            platform: Platform.isIOS ? 'IOS' : 'ANDROID',
            deviceName: Platform.isIOS
                ? 'Pool Station iOS'
                : 'Pool Station Android',
            appVersion: '1.0.0',
          );
      state = state.copyWith(registeredUserId: userId, fcmReady: true);
      debugPrint('[Push] Device registered for user=$userId');
    } catch (e) {
      debugPrint('[Push] Register device failed: $e');
    } finally {
      _registering = false;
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
        debugPrint('[Push] Device unregistered on logout');
      } catch (e) {
        debugPrint('[Push] Unregister failed on logout: $e');
      }
    }
    state = state.copyWith(clearRegisteredUser: true);
  }
}

final pushNotificationProvider =
    NotifierProvider<PushNotificationNotifier, PushNotificationState>(
  PushNotificationNotifier.new,
);
