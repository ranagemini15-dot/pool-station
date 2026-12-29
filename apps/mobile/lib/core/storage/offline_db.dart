import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

const String _kDbName = 'pool_station_offline.db';
const int _kDbVersion = 3;
const Uuid _kUuid = Uuid();

/// Item pada tabel `offline_sync_queue`.
/// PENTING: Token JWT / refresh token TIDAK pernah disimpan di SQLite.
class OfflineSyncItem {
  const OfflineSyncItem({
    required this.clientTxId,
    this.bookingId,
    required this.actionType,
    required this.endpoint,
    required this.method,
    required this.payloadJson,
    required this.status,
    required this.retryCount,
    this.nextRetryAt,
    this.lastError,
    required this.clientCreatedAt,
    required this.updatedAt,
  });

  final String clientTxId;
  final String? bookingId;

  /// PRE_CHECKOUT | CHECK_OUT | CHECK_IN | POST_CHECKIN | INCIDENT_REPORT | ISSUE_REPORT
  final String actionType;
  final String endpoint;
  final String method;
  final String payloadJson;

  /// PENDING | UPLOADING_MEDIA | SYNCING | CONFLICT | FAILED | SYNCED
  final String status;
  final int retryCount;
  final String? nextRetryAt;
  final String? lastError;
  final String clientCreatedAt;
  final String updatedAt;

  Map<String, dynamic> get decodedPayload {
    try {
      final raw = jsonDecode(payloadJson);
      if (raw is Map<String, dynamic>) return Map<String, dynamic>.from(raw);
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (_) {}
    return <String, dynamic>{};
  }

  String get actionLabel {
    switch (actionType) {
      case 'PRE_CHECKOUT':
        return 'Ceklist Awal (Pre-Check-Out)';
      case 'CHECK_OUT':
        return 'Serah Terima Check-Out';
      case 'CHECK_IN':
        return 'Serah Terima Check-In';
      case 'POST_CHECKIN':
        return 'Inspeksi Akhir (Post-Check-In)';
      case 'INCIDENT_REPORT':
        return 'Laporan Insiden';
      case 'ISSUE_REPORT':
        return 'Laporan Kerusakan / Issue';
      case 'DRIVER_EXPENSE':
        return 'Laporan Biaya Perjalanan';
      default:
        return actionType;
    }
  }

  factory OfflineSyncItem.fromMap(Map<String, Object?> m) {
    return OfflineSyncItem(
      clientTxId: (m['client_tx_id'] ?? '').toString(),
      bookingId: m['booking_id'] as String?,
      actionType: (m['action_type'] ?? '').toString(),
      endpoint: (m['endpoint'] ?? '').toString(),
      method: (m['method'] ?? 'POST').toString(),
      payloadJson: (m['payload_json'] ?? '{}').toString(),
      status: (m['status'] ?? 'PENDING').toString(),
      retryCount: (m['retry_count'] as int?) ?? 0,
      nextRetryAt: m['next_retry_at'] as String?,
      lastError: m['last_error'] as String?,
      clientCreatedAt: (m['client_created_at'] ?? '').toString(),
      updatedAt: (m['updated_at'] ?? '').toString(),
    );
  }
}

/// Item pada tabel `offline_media_queue` (hanya path file lokal, bukan BLOB).
class OfflineMediaItem {
  const OfflineMediaItem({
    required this.id,
    required this.clientTxId,
    required this.localFilePath,
    required this.category,
    this.remoteUrl,
    required this.status,
    required this.retryCount,
    this.lastError,
  });

  final String id;
  final String clientTxId;
  final String localFilePath;

  /// ODOMETER | BODY_FRONT | BODY_BACK | BODY_LEFT | BODY_RIGHT | DAMAGE | RECEIPT
  final String category;
  final String? remoteUrl;

  /// PENDING | UPLOADED | FAILED
  final String status;
  final int retryCount;
  final String? lastError;

  factory OfflineMediaItem.fromMap(Map<String, Object?> m) {
    return OfflineMediaItem(
      id: (m['id'] ?? '').toString(),
      clientTxId: (m['client_tx_id'] ?? '').toString(),
      localFilePath: (m['local_file_path'] ?? '').toString(),
      category: (m['category'] ?? 'DAMAGE').toString(),
      remoteUrl: m['remote_url'] as String?,
      status: (m['status'] ?? 'PENDING').toString(),
      retryCount: (m['retry_count'] as int?) ?? 0,
      lastError: m['last_error'] as String?,
    );
  }
}

/// Baris pada tabel `offline_gps_buffer`.
class OfflineGpsRow {
  const OfflineGpsRow({
    required this.id,
    required this.bookingId,
    required this.lat,
    required this.lon,
    this.speed,
    this.accuracy,
    this.batteryLevel,
    this.isCharging,
    this.isMockLocation,
    required this.eventType,
    required this.recordedAt,
    required this.synced,
  });

  final int id;
  final String bookingId;
  final double lat;
  final double lon;
  final double? speed;
  final double? accuracy;
  final int? batteryLevel;
  final bool? isCharging;
  final bool? isMockLocation;

  /// PING | GPS_DISABLED | PERMISSION_REVOKED
  final String eventType;
  final String recordedAt;
  final int synced;

  factory OfflineGpsRow.fromMap(Map<String, Object?> m) {
    bool? optBool(Object? v) {
      if (v == null) return null;
      if (v is bool) return v;
      if (v is num) return v != 0;
      return v.toString() == '1' || v.toString().toLowerCase() == 'true';
    }

    return OfflineGpsRow(
      id: (m['id'] as int?) ?? 0,
      bookingId: (m['booking_id'] ?? '').toString(),
      lat: ((m['lat'] as num?) ?? 0).toDouble(),
      lon: ((m['lon'] as num?) ?? 0).toDouble(),
      speed: (m['speed'] as num?)?.toDouble(),
      accuracy: (m['accuracy'] as num?)?.toDouble(),
      batteryLevel: (m['battery_level'] as num?)?.toInt(),
      isCharging: optBool(m['is_charging']),
      isMockLocation: optBool(m['is_mock_location']),
      eventType: (m['event_type'] ?? 'PING').toString(),
      recordedAt: (m['recorded_at'] ?? '').toString(),
      synced: (m['synced'] as int?) ?? 0,
    );
  }
}

class OfflineMediaDraft {
  const OfflineMediaDraft({
    required this.localFilePath,
    required this.category,
  });

  final String localFilePath;
  final String category;
}

/// Singleton SQLite database lokal untuk antrean offline, media, buffer GPS, dan cache checklist.
class OfflineDb {
  OfflineDb._();

  static final OfflineDb instance = OfflineDb._();
  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null && existing.isOpen) return existing;
    final dir = await getDatabasesPath();
    final dbPath = p.join(dir, _kDbName);
    _db = await openDatabase(
      dbPath,
      version: _kDbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    return _db!;
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final cols = await db.rawQuery('PRAGMA table_info(offline_gps_buffer)');
      final existing =
          cols.map((r) => (r['name'] ?? '').toString()).toSet();
      if (!existing.contains('battery_level')) {
        await db.execute(
          'ALTER TABLE offline_gps_buffer ADD COLUMN battery_level INTEGER',
        );
      }
      if (!existing.contains('is_charging')) {
        await db.execute(
          'ALTER TABLE offline_gps_buffer ADD COLUMN is_charging INTEGER',
        );
      }
      if (!existing.contains('is_mock_location')) {
        await db.execute(
          'ALTER TABLE offline_gps_buffer ADD COLUMN is_mock_location INTEGER',
        );
      }
      await db.execute('''
        CREATE TABLE IF NOT EXISTS offline_form_drafts (
          draft_key TEXT PRIMARY KEY,
          task_kind TEXT NOT NULL,
          task_id TEXT NOT NULL,
          phase TEXT NOT NULL,
          payload_json TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS cached_tracking_config (
          cache_key TEXT PRIMARY KEY,
          config_json TEXT NOT NULL,
          cached_at TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS cached_fuel_types (
          cache_key TEXT PRIMARY KEY,
          items_json TEXT NOT NULL,
          cached_at TEXT NOT NULL
        )
      ''');
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE offline_sync_queue (
        client_tx_id TEXT PRIMARY KEY,
        booking_id TEXT,
        action_type TEXT NOT NULL,
        endpoint TEXT NOT NULL,
        method TEXT NOT NULL DEFAULT 'POST',
        payload_json TEXT NOT NULL,
        status TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        next_retry_at TEXT,
        last_error TEXT,
        client_created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_offline_sync_status_retry ON offline_sync_queue (status, next_retry_at)',
    );

    await db.execute('''
      CREATE TABLE offline_media_queue (
        id TEXT PRIMARY KEY,
        client_tx_id TEXT NOT NULL,
        local_file_path TEXT NOT NULL,
        category TEXT NOT NULL,
        remote_url TEXT,
        status TEXT NOT NULL,
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_offline_media_tx ON offline_media_queue (client_tx_id)',
    );

    await db.execute('''
      CREATE TABLE offline_gps_buffer (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        booking_id TEXT NOT NULL,
        lat REAL NOT NULL,
        lon REAL NOT NULL,
        speed REAL,
        accuracy REAL,
        battery_level INTEGER,
        is_charging INTEGER,
        is_mock_location INTEGER,
        event_type TEXT NOT NULL DEFAULT 'PING',
        recorded_at TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_offline_gps_sync ON offline_gps_buffer (synced, booking_id, recorded_at)',
    );

    await db.execute('''
      CREATE TABLE cached_inspection_templates (
        vehicle_category TEXT PRIMARY KEY,
        templates_json TEXT NOT NULL,
        cached_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS offline_form_drafts (
        draft_key TEXT PRIMARY KEY,
        task_kind TEXT NOT NULL,
        task_id TEXT NOT NULL,
        phase TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_tracking_config (
        cache_key TEXT PRIMARY KEY,
        config_json TEXT NOT NULL,
        cached_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS cached_fuel_types (
        cache_key TEXT PRIMARY KEY,
        items_json TEXT NOT NULL,
        cached_at TEXT NOT NULL
      )
    ''');
  }

  // --------------------------------------------------------------------------
  // Media file helpers (simpan di direktori dokumen lokal, BUKAN BLOB SQLite)
  // --------------------------------------------------------------------------

  static Future<String> persistMediaBytesToAppDocs(
    Uint8List bytes, {
    String ext = 'jpg',
    String prefix = 'media',
  }) async {
    final baseDir = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(baseDir.path, 'offline_media'));
    if (!await mediaDir.exists()) {
      await mediaDir.create(recursive: true);
    }
    final filename = '${prefix}_${_kUuid.v4()}.$ext';
    final file = File(p.join(mediaDir.path, filename));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static Future<String?> persistDataUrlToAppDocs(
    String dataUrl, {
    String prefix = 'media',
  }) async {
    final trimmed = dataUrl.trim();
    if (trimmed.isEmpty) return null;
    if (!trimmed.startsWith('data:')) {
      return null;
    }
    final commaIdx = trimmed.indexOf(',');
    if (commaIdx < 0) return null;
    final b64 = trimmed.substring(commaIdx + 1);
    final bytes = base64Decode(b64);
    final ext = trimmed.contains('image/png') ? 'png' : 'jpg';
    return persistMediaBytesToAppDocs(bytes, ext: ext, prefix: prefix);
  }

  static Future<String?> persistDataUrlToAppDocsDeterministic(
    String dataUrl, {
    required String filename,
  }) async {
    final trimmed = dataUrl.trim();
    if (trimmed.isEmpty || !trimmed.startsWith('data:')) return null;
    final commaIdx = trimmed.indexOf(',');
    if (commaIdx < 0) return null;
    final b64 = trimmed.substring(commaIdx + 1);
    final bytes = base64Decode(b64);
    final baseDir = await getApplicationDocumentsDirectory();
    final draftDir = Directory(p.join(baseDir.path, 'offline_drafts'));
    if (!await draftDir.exists()) {
      await draftDir.create(recursive: true);
    }
    final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final file = File(p.join(draftDir.path, safeName));
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  static Future<String?> readLocalFileAsDataUrl(String path) async {
    if (path.trim().isEmpty) return null;
    try {
      final f = File(path);
      if (!await f.exists()) return null;
      final bytes = await f.readAsBytes();
      final lower = path.toLowerCase();
      final mime = lower.endsWith('.png') ? 'image/png' : 'image/jpeg';
      return 'data:$mime;base64,${base64Encode(bytes)}';
    } catch (_) {
      return null;
    }
  }

  static Future<void> deleteLocalMediaFile(String path) async {
    if (path.trim().isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }

  // --------------------------------------------------------------------------
  // offline_sync_queue + offline_media_queue
  // --------------------------------------------------------------------------

  Future<void> enqueueTransaction({
    required String clientTxId,
    String? bookingId,
    required String actionType,
    required String endpoint,
    String method = 'POST',
    required Map<String, dynamic> payload,
    List<OfflineMediaDraft> media = const [],
  }) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      await txn.insert(
        'offline_sync_queue',
        {
          'client_tx_id': clientTxId,
          'booking_id': bookingId,
          'action_type': actionType,
          'endpoint': endpoint,
          'method': method.toUpperCase(),
          'payload_json': jsonEncode(payload),
          'status': 'PENDING',
          'retry_count': 0,
          'next_retry_at': null,
          'last_error': null,
          'client_created_at': nowIso,
          'updated_at': nowIso,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      for (final m in media) {
        await txn.insert('offline_media_queue', {
          'id': _kUuid.v4(),
          'client_tx_id': clientTxId,
          'local_file_path': m.localFilePath,
          'category': m.category,
          'remote_url': null,
          'status': 'PENDING',
          'retry_count': 0,
          'last_error': null,
        });
      }
    });
  }

  Future<List<OfflineSyncItem>> listActiveQueueItems() async {
    final db = await database;
    final rows = await db.query(
      'offline_sync_queue',
      where: "status <> 'SYNCED'",
      orderBy: 'client_created_at ASC',
    );
    return rows.map(OfflineSyncItem.fromMap).toList();
  }

  Future<List<OfflineSyncItem>> listDueItems({int maxRetries = 8}) async {
    final db = await database;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final rows = await db.query(
      'offline_sync_queue',
      where:
          "status IN ('PENDING', 'UPLOADING_MEDIA', 'SYNCING', 'FAILED') AND retry_count < ? AND (next_retry_at IS NULL OR next_retry_at <= ?)",
      whereArgs: [maxRetries, nowIso],
      orderBy: 'client_created_at ASC',
    );
    return rows.map(OfflineSyncItem.fromMap).toList();
  }

  Future<void> updateSyncItemStatus(
    String clientTxId, {
    required String status,
    int? retryCount,
    String? nextRetryAt,
    bool clearNextRetry = false,
    String? lastError,
    bool clearError = false,
    String? payloadJson,
  }) async {
    final db = await database;
    final data = <String, Object?>{
      'status': status,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (retryCount != null) data['retry_count'] = retryCount;
    if (clearNextRetry) {
      data['next_retry_at'] = null;
    } else if (nextRetryAt != null) {
      data['next_retry_at'] = nextRetryAt;
    }
    if (clearError) {
      data['last_error'] = null;
    } else if (lastError != null) {
      data['last_error'] = lastError;
    }
    if (payloadJson != null) data['payload_json'] = payloadJson;

    await db.update(
      'offline_sync_queue',
      data,
      where: 'client_tx_id = ?',
      whereArgs: [clientTxId],
    );
  }

  Future<List<OfflineMediaItem>> listMediaForTx(String clientTxId) async {
    final db = await database;
    final rows = await db.query(
      'offline_media_queue',
      where: 'client_tx_id = ?',
      whereArgs: [clientTxId],
    );
    return rows.map(OfflineMediaItem.fromMap).toList();
  }

  Future<void> updateMediaItem(
    String id, {
    required String status,
    String? remoteUrl,
    int? retryCount,
    String? lastError,
  }) async {
    final db = await database;
    final data = <String, Object?>{'status': status};
    if (remoteUrl != null) data['remote_url'] = remoteUrl;
    if (retryCount != null) data['retry_count'] = retryCount;
    if (lastError != null) data['last_error'] = lastError;
    await db.update(
      'offline_media_queue',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteTransactionAndMedia(String clientTxId) async {
    final media = await listMediaForTx(clientTxId);
    for (final m in media) {
      await deleteLocalMediaFile(m.localFilePath);
    }
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'offline_media_queue',
        where: 'client_tx_id = ?',
        whereArgs: [clientTxId],
      );
      await txn.delete(
        'offline_sync_queue',
        where: 'client_tx_id = ?',
        whereArgs: [clientTxId],
      );
    });
  }

  Future<void> deleteMediaFilesForSyncedTx(String clientTxId) async {
    final media = await listMediaForTx(clientTxId);
    for (final m in media) {
      await deleteLocalMediaFile(m.localFilePath);
    }
  }

  Future<void> cleanupOldSynced(Duration maxAge) async {
    final db = await database;
    final cutoff = DateTime.now().toUtc().subtract(maxAge).toIso8601String();
    final oldRows = await db.query(
      'offline_sync_queue',
      columns: ['client_tx_id'],
      where: "status = 'SYNCED' AND updated_at < ?",
      whereArgs: [cutoff],
    );
    for (final row in oldRows) {
      final txId = (row['client_tx_id'] ?? '').toString();
      if (txId.isEmpty) continue;
      await deleteTransactionAndMedia(txId);
    }
  }

  // --------------------------------------------------------------------------
  // offline_gps_buffer
  // --------------------------------------------------------------------------

  Future<int> insertGpsPoint({
    required String bookingId,
    required double lat,
    required double lon,
    double? speed,
    double? accuracy,
    int? batteryLevel,
    bool? isCharging,
    bool? isMockLocation,
    String eventType = 'PING',
    required DateTime recordedAt,
  }) async {
    final db = await database;
    return db.insert('offline_gps_buffer', {
      'booking_id': bookingId,
      'lat': lat,
      'lon': lon,
      'speed': speed,
      'accuracy': accuracy,
      'battery_level': batteryLevel,
      'is_charging': isCharging == null ? null : (isCharging ? 1 : 0),
      'is_mock_location':
          isMockLocation == null ? null : (isMockLocation ? 1 : 0),
      'event_type': eventType,
      'recorded_at': recordedAt.toUtc().toIso8601String(),
      'synced': 0,
    });
  }

  Future<int> countUnsyncedGps({String? bookingId}) async {
    final db = await database;
    final rows = bookingId == null || bookingId.isEmpty
        ? await db.rawQuery(
            'SELECT COUNT(*) AS cnt FROM offline_gps_buffer WHERE synced = 0',
          )
        : await db.rawQuery(
            'SELECT COUNT(*) AS cnt FROM offline_gps_buffer WHERE synced = 0 AND booking_id = ?',
            [bookingId],
          );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<List<OfflineGpsRow>> listUnsyncedGpsBatch({
    String? bookingId,
    int limit = 80,
  }) async {
    final db = await database;
    final rows = bookingId == null || bookingId.isEmpty
        ? await db.query(
            'offline_gps_buffer',
            where: 'synced = 0',
            orderBy: 'recorded_at ASC, id ASC',
            limit: limit,
          )
        : await db.query(
            'offline_gps_buffer',
            where: 'synced = 0 AND booking_id = ?',
            whereArgs: [bookingId],
            orderBy: 'recorded_at ASC, id ASC',
            limit: limit,
          );
    return rows.map(OfflineGpsRow.fromMap).toList();
  }

  Future<void> deleteGpsRowsByIds(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete(
      'offline_gps_buffer',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  Future<void> deleteGpsRowsForBooking(String bookingId) async {
    final db = await database;
    await db.delete(
      'offline_gps_buffer',
      where: 'booking_id = ?',
      whereArgs: [bookingId],
    );
  }

  // --------------------------------------------------------------------------
  // cached_inspection_templates
  // --------------------------------------------------------------------------

  Future<void> saveInspectionTemplatesCache(
    String vehicleCategory,
    List<Map<String, dynamic>> templates,
  ) async {
    final db = await database;
    final key = vehicleCategory.trim().toUpperCase();
    await db.insert(
      'cached_inspection_templates',
      {
        'vehicle_category': key,
        'templates_json': jsonEncode(templates),
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> loadInspectionTemplatesCache(
    String vehicleCategory,
  ) async {
    final db = await database;
    final key = vehicleCategory.trim().toUpperCase();
    final rows = await db.query(
      'cached_inspection_templates',
      where: 'vehicle_category = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return const [];
    try {
      final raw = jsonDecode((rows.first['templates_json'] ?? '[]').toString());
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  // --------------------------------------------------------------------------
  // offline_form_drafts (auto-save Pre/Post-Flight tahan HP mati baterai)
  // --------------------------------------------------------------------------

  Future<void> saveFormDraft({
    required String draftKey,
    required String taskKind,
    required String taskId,
    required String phase,
    required Map<String, dynamic> payload,
  }) async {
    final db = await database;
    await db.insert(
      'offline_form_drafts',
      {
        'draft_key': draftKey,
        'task_kind': taskKind,
        'task_id': taskId,
        'phase': phase,
        'payload_json': jsonEncode(payload),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> loadFormDraft(String draftKey) async {
    final db = await database;
    final rows = await db.query(
      'offline_form_drafts',
      where: 'draft_key = ?',
      whereArgs: [draftKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      final raw = jsonDecode((rows.first['payload_json'] ?? '{}').toString());
      if (raw is Map<String, dynamic>) return Map<String, dynamic>.from(raw);
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (_) {}
    return null;
  }

  Future<void> deleteFormDraft(
    String draftKey, {
    List<String> localPhotoPaths = const [],
  }) async {
    for (final path in localPhotoPaths) {
      await deleteLocalMediaFile(path);
    }
    final db = await database;
    await db.delete(
      'offline_form_drafts',
      where: 'draft_key = ?',
      whereArgs: [draftKey],
    );
  }

  // --------------------------------------------------------------------------
  // cached_tracking_config & cached_fuel_types (v3)
  // --------------------------------------------------------------------------

  Future<String> saveBytesToLocalMedia(Uint8List bytes, String filename) async {
    final docDir = await getApplicationDocumentsDirectory();
    final mediaDir = Directory(p.join(docDir.path, 'offline_media'));
    if (!await mediaDir.exists()) {
      await mediaDir.create(recursive: true);
    }
    final safeName = filename.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final filePath = p.join(
      mediaDir.path,
      '${DateTime.now().millisecondsSinceEpoch}_${_kUuid.v4().substring(0, 8)}_$safeName',
    );
    await File(filePath).writeAsBytes(bytes, flush: true);
    return filePath;
  }

  Future<void> saveTrackingConfigCache(
    String key,
    Map<String, dynamic> configJson,
  ) async {
    final db = await database;
    await db.insert(
      'cached_tracking_config',
      {
        'cache_key': key,
        'config_json': jsonEncode(configJson),
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> getTrackingConfigCache(String key) async {
    final db = await database;
    final rows = await db.query(
      'cached_tracking_config',
      where: 'cache_key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      final raw = jsonDecode((rows.first['config_json'] ?? '{}').toString());
      if (raw is Map<String, dynamic>) return Map<String, dynamic>.from(raw);
      if (raw is Map) return Map<String, dynamic>.from(raw);
    } catch (_) {}
    return null;
  }

  Future<void> saveFuelTypesCache(List<Map<String, dynamic>> items) async {
    final db = await database;
    await db.insert(
      'cached_fuel_types',
      {
        'cache_key': 'FUEL_TYPE',
        'items_json': jsonEncode(items),
        'cached_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<Map<String, dynamic>>> getFuelTypesCache() async {
    final db = await database;
    final rows = await db.query(
      'cached_fuel_types',
      where: 'cache_key = ?',
      whereArgs: ['FUEL_TYPE'],
      limit: 1,
    );
    if (rows.isEmpty) return const [];
    try {
      final raw = jsonDecode((rows.first['items_json'] ?? '[]').toString());
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return const [];
  }
}
