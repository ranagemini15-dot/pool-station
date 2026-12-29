import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../models/models.dart';
import '../network/api_error.dart';
import '../network/pool_station_api.dart';
import '../storage/offline_db.dart';

const int _kMaxRetries = 8;
const List<int> _kBackoffSeconds = [15, 30, 60, 300, 900, 900, 900, 900];
const Uuid _kTxUuid = Uuid();

class OfflineSyncState {
  const OfflineSyncState({
    this.items = const [],
    this.gpsBufferedCount = 0,
    this.isSyncing = false,
    this.isOnline = true,
    this.lastSyncedAt,
    this.lastMessage,
  });

  final List<OfflineSyncItem> items;
  final int gpsBufferedCount;
  final bool isSyncing;
  final bool isOnline;
  final DateTime? lastSyncedAt;
  final String? lastMessage;

  int get pendingCount => items
      .where(
        (i) =>
            i.status == 'PENDING' ||
            i.status == 'UPLOADING_MEDIA' ||
            i.status == 'SYNCING',
      )
      .length;

  int get conflictCount => items.where((i) => i.status == 'CONFLICT').length;

  int get failedCount => items.where((i) => i.status == 'FAILED').length;

  int get totalAttentionCount =>
      pendingCount + conflictCount + failedCount + (gpsBufferedCount > 0 ? 1 : 0);

  bool get hasAnyActivity =>
      isSyncing ||
      pendingCount > 0 ||
      conflictCount > 0 ||
      failedCount > 0 ||
      gpsBufferedCount > 0;

  OfflineSyncState copyWith({
    List<OfflineSyncItem>? items,
    int? gpsBufferedCount,
    bool? isSyncing,
    bool? isOnline,
    DateTime? lastSyncedAt,
    String? lastMessage,
    bool clearMessage = false,
  }) {
    return OfflineSyncState(
      items: items ?? this.items,
      gpsBufferedCount: gpsBufferedCount ?? this.gpsBufferedCount,
      isSyncing: isSyncing ?? this.isSyncing,
      isOnline: isOnline ?? this.isOnline,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastMessage: clearMessage ? null : (lastMessage ?? this.lastMessage),
    );
  }
}

class OfflineSyncNotifier extends Notifier<OfflineSyncState> {
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  bool _running = false; // Single-flight queue lock

  @override
  OfflineSyncState build() {
    ref.onDispose(() {
      _connSub?.cancel();
      _connSub = null;
    });
    _init();
    return const OfflineSyncState();
  }

  Future<void> _init() async {
    await refreshState();
    try {
      final results = await Connectivity().checkConnectivity();
      final online = results.any((r) => r != ConnectivityResult.none);
      state = state.copyWith(isOnline: online);
      if (online && (state.pendingCount > 0 || state.gpsBufferedCount > 0)) {
        unawaited(syncNow());
      }
      _connSub = Connectivity().onConnectivityChanged.listen((next) {
        final nowOnline = next.any((r) => r != ConnectivityResult.none);
        final wasOffline = !state.isOnline;
        state = state.copyWith(isOnline: nowOnline);
        if (nowOnline && wasOffline) {
          unawaited(syncNow());
        } else if (nowOnline &&
            (state.pendingCount > 0 || state.gpsBufferedCount > 0)) {
          unawaited(syncNow());
        }
      });
    } catch (_) {
      // Abaikan jika platform tidak mendukung listener konektivitas.
    }
  }

  Future<void> refreshState() async {
    try {
      final items = await OfflineDb.instance.listActiveQueueItems();
      final gpsCount = await OfflineDb.instance.countUnsyncedGps();
      state = state.copyWith(items: items, gpsBufferedCount: gpsCount);
    } catch (_) {}
  }

  /// Simpan transaksi offline (plus media file lokal di AppDocs, bukan BLOB).
  Future<String> enqueueTransaction({
    String? clientTxId,
    String? bookingId,
    required String actionType,
    required String endpoint,
    String method = 'POST',
    required Map<String, dynamic> payload,
    List<OfflineMediaDraft> media = const [],
  }) async {
    final txId = (clientTxId != null && clientTxId.isNotEmpty)
        ? clientTxId
        : _kTxUuid.v4();
    await OfflineDb.instance.enqueueTransaction(
      clientTxId: txId,
      bookingId: bookingId,
      actionType: actionType,
      endpoint: endpoint,
      method: method,
      payload: payload,
      media: media,
    );
    await refreshState();
    return txId;
  }

  Future<void> cacheInspectionTemplates(
    String vehicleCategory,
    List<InspectionTemplateModel> templates,
  ) async {
    try {
      final maps = templates
          .map(
            (t) => <String, dynamic>{
              'id': t.id,
              'vehicle_category': t.vehicleCategory,
              'item_code': t.itemCode,
              'item_label': t.itemLabel,
              'is_required': t.isRequired,
              'sort_order': t.sortOrder,
            },
          )
          .toList();
      await OfflineDb.instance
          .saveInspectionTemplatesCache(vehicleCategory, maps);
    } catch (_) {}
  }

  Future<List<InspectionTemplateModel>> loadCachedInspectionTemplates(
    String vehicleCategory,
  ) async {
    try {
      final maps =
          await OfflineDb.instance.loadInspectionTemplatesCache(vehicleCategory);
      return maps.map(InspectionTemplateModel.fromJson).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> retryItem(String clientTxId) async {
    await OfflineDb.instance.updateSyncItemStatus(
      clientTxId,
      status: 'PENDING',
      retryCount: 0,
      clearNextRetry: true,
      clearError: true,
    );
    await refreshState();
    await syncNow();
  }

  Future<void> discardItem(String clientTxId) async {
    await OfflineDb.instance.deleteTransactionAndMedia(clientTxId);
    await refreshState();
  }

  /// Jalankan sinkronisasi single-flight (2-tahap upload media -> submit idempotent + batch GPS).
  Future<({int syncedTx, int syncedGps, int conflicts, int remaining})>
      syncNow() async {
    if (_running) {
      return (
        syncedTx: 0,
        syncedGps: 0,
        conflicts: state.conflictCount,
        remaining: state.pendingCount,
      );
    }

    _running = true;
    state = state.copyWith(isSyncing: true, clearMessage: true);
    var syncedTx = 0;
    var syncedGps = 0;
    var conflicts = 0;

    try {
      final api = ref.read(poolStationApiProvider);
      final dueItems = await OfflineDb.instance.listDueItems(
        maxRetries: _kMaxRetries,
      );

      for (final item in dueItems) {
        final stopForAuth = await _processSingleItem(api, item);
        if (stopForAuth) {
          state = state.copyWith(
            lastMessage: 'Sesi perlu diperbarui. Sinkronisasi dijeda sementara.',
          );
          break;
        }
      }

      // Flush GPS buffer secara batch (maks. 80 titik per request)
      syncedGps = await _flushGpsBuffer(api);

      // Bersihkan baris SYNCED yang lebih tua dari 7 hari
      await OfflineDb.instance.cleanupOldSynced(const Duration(days: 7));

      await refreshState();
      syncedTx = dueItems
          .where(
            (orig) => !state.items.any((cur) => cur.clientTxId == orig.clientTxId),
          )
          .length;
      conflicts = state.conflictCount;

      if (syncedTx > 0 || syncedGps > 0) {
        state = state.copyWith(
          lastSyncedAt: DateTime.now(),
          lastMessage:
              'Sinkronisasi selesai ($syncedTx transaksi, $syncedGps titik GPS).',
        );
      }
    } finally {
      _running = false;
      state = state.copyWith(isSyncing: false);
    }

    return (
      syncedTx: syncedTx,
      syncedGps: syncedGps,
      conflicts: conflicts,
      remaining: state.pendingCount,
    );
  }

  /// Mengembalikan true bila HTTP 401 terjadi (jeda sync sampai token diperbarui).
  Future<bool> _processSingleItem(
    PoolStationApi api,
    OfflineSyncItem item,
  ) async {
    final db = OfflineDb.instance;
    final mediaItems = await db.listMediaForTx(item.clientTxId);
    final uploadedUrls = <String>[];

    // Tahap 1: Upload file media yang belum UPLOADED
    if (mediaItems.isNotEmpty) {
      await db.updateSyncItemStatus(
        item.clientTxId,
        status: 'UPLOADING_MEDIA',
        clearError: true,
      );
      for (final m in mediaItems) {
        if (m.status == 'UPLOADED' &&
            m.remoteUrl != null &&
            m.remoteUrl!.isNotEmpty) {
          uploadedUrls.add(m.remoteUrl!);
          continue;
        }

        final f = File(m.localFilePath);
        if (!await f.exists()) {
          await db.updateMediaItem(
            m.id,
            status: 'FAILED',
            retryCount: m.retryCount + 1,
            lastError: 'File foto lokal tidak ditemukan.',
          );
          continue;
        }

        try {
          final folderCat = switch (m.category.toUpperCase()) {
            'RECEIPT' => 'receipts',
            'DAMAGE' => 'incidents',
            _ => 'inspections',
          };
          final remoteUrl = await api.uploadOfflineMediaFile(
            m.localFilePath,
            category: folderCat,
          );
          await db.updateMediaItem(
            m.id,
            status: 'UPLOADED',
            remoteUrl: remoteUrl,
          );
          uploadedUrls.add(remoteUrl);
        } on ApiException catch (e) {
          if (e.statusCode == 401) {
            return true;
          }
          await db.updateMediaItem(
            m.id,
            status: 'FAILED',
            retryCount: m.retryCount + 1,
            lastError: e.message,
          );
          await _scheduleRetry(item, e.message);
          return false;
        } catch (e) {
          await db.updateMediaItem(
            m.id,
            status: 'FAILED',
            retryCount: m.retryCount + 1,
            lastError: e.toString(),
          );
          await _scheduleRetry(item, 'Gagal unggah foto: $e');
          return false;
        }
      }
    }

    // Tahap 2: Sisipkan remote_url ke payload_json dan kirim dengan Idempotency-Key
    final payload = item.decodedPayload;
    payload['client_created_at'] = item.clientCreatedAt;
    if (uploadedUrls.isNotEmpty) {
      if (item.actionType == 'DRIVER_EXPENSE') {
        payload['receipt_image_url'] = uploadedUrls.first;
      } else {
        final existingRaw = payload['photo_urls'];
        final existing = existingRaw is List
            ? existingRaw.map((e) => e.toString()).toList()
            : <String>[];
        for (final u in uploadedUrls) {
          if (!existing.contains(u)) existing.add(u);
        }
        payload['photo_urls'] = existing;
      }
    }

    await db.updateSyncItemStatus(
      item.clientTxId,
      status: 'SYNCING',
      payloadJson: jsonEncode(payload),
    );

    try {
      await api.executeQueuedRequest(
        method: item.method,
        endpoint: item.endpoint,
        payload: payload,
        idempotencyKey: item.clientTxId,
      );
      await db.updateSyncItemStatus(
        item.clientTxId,
        status: 'SYNCED',
        clearNextRetry: true,
        clearError: true,
      );
      // Hapus file foto lokal sementara HANYA setelah transaksi terkonfirmasi SYNCED
      await db.deleteMediaFilesForSyncedTx(item.clientTxId);
      return false;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await db.updateSyncItemStatus(item.clientTxId, status: 'PENDING');
        return true;
      }
      if (e.statusCode == 409) {
        await db.updateSyncItemStatus(
          item.clientTxId,
          status: 'CONFLICT',
          lastError: e.message,
          clearNextRetry: true,
        );
        return false;
      }
      if (e.statusCode == 400 || e.statusCode == 422) {
        await db.updateSyncItemStatus(
          item.clientTxId,
          status: 'FAILED',
          retryCount: _kMaxRetries,
          lastError: e.message,
          clearNextRetry: true,
        );
        return false;
      }
      // Network error / 5xx / 429 -> exponential backoff
      await _scheduleRetry(item, e.message);
      return false;
    } catch (e) {
      await _scheduleRetry(item, e.toString());
      return false;
    }
  }

  Future<void> _scheduleRetry(OfflineSyncItem item, String errorMessage) async {
    final nextRetry = item.retryCount + 1;
    final delaySec = nextRetry <= _kBackoffSeconds.length
        ? _kBackoffSeconds[nextRetry - 1]
        : _kBackoffSeconds.last;
    final nextAt = DateTime.now()
        .toUtc()
        .add(Duration(seconds: delaySec))
        .toIso8601String();
    await OfflineDb.instance.updateSyncItemStatus(
      item.clientTxId,
      status: nextRetry >= _kMaxRetries ? 'FAILED' : 'PENDING',
      retryCount: nextRetry,
      nextRetryAt: nextRetry >= _kMaxRetries ? null : nextAt,
      clearNextRetry: nextRetry >= _kMaxRetries,
      lastError: errorMessage,
    );
  }

  Future<int> _flushGpsBuffer(PoolStationApi api) async {
    var totalSent = 0;
    for (var round = 0; round < 5; round++) {
      final batch = await OfflineDb.instance.listUnsyncedGpsBatch(limit: 80);
      if (batch.isEmpty) break;

      final payloadPoints = batch
          .map(
            (r) => <String, dynamic>{
              'booking_id': r.bookingId,
              'latitude': r.lat,
              'longitude': r.lon,
              if (r.speed != null) 'speed_kmh': r.speed,
              if (r.accuracy != null) 'accuracy_m': r.accuracy,
              if (r.batteryLevel != null) 'battery_level': r.batteryLevel,
              if (r.isCharging != null) 'is_charging': r.isCharging,
              if (r.isMockLocation != null)
                'is_mock_location': r.isMockLocation,
              'event_type': r.eventType,
              'source': 'MOBILE_GPS',
              'recorded_at': r.recordedAt,
            },
          )
          .toList();

      final batchKey = 'gps-batch-${batch.first.id}-${batch.last.id}';
      try {
        await api.ingestTelemetryBatch(
          points: payloadPoints,
          idempotencyKey: batchKey,
        );
        await OfflineDb.instance.deleteGpsRowsByIds(
          batch.map((e) => e.id).toList(),
        );
        totalSent += batch.length;
      } on ApiException catch (e) {
        if (e.statusCode == 401 || e.isNetworkError || e.statusCode >= 500) {
          break;
        }
        // Payload invalid tidak boleh mengunci antrean GPS selamanya
        break;
      } catch (_) {
        break;
      }
    }
    return totalSent;
  }
}

final offlineSyncProvider =
    NotifierProvider<OfflineSyncNotifier, OfflineSyncState>(
  OfflineSyncNotifier.new,
);
