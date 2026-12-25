import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../network/pool_station_api.dart';

const String _kHandoverOfflineQueueKey = 'pool_station_handover_offline_queue_v1';

class QueuedHandoverItem {
  const QueuedHandoverItem({
    required this.id,
    required this.bookingId,
    required this.mode,
    required this.payloadJson,
    required this.queuedAt,
  });

  final String id;
  final String bookingId;
  final String mode; // CHECK_OUT | CHECK_IN
  final Map<String, dynamic> payloadJson;
  final String queuedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'booking_id': bookingId,
        'mode': mode,
        'payload_json': payloadJson,
        'queued_at': queuedAt,
      };

  factory QueuedHandoverItem.fromJson(Map<String, dynamic> json) {
    return QueuedHandoverItem(
      id: (json['id'] ?? '').toString(),
      bookingId: (json['booking_id'] ?? '').toString(),
      mode: (json['mode'] ?? 'CHECK_OUT').toString(),
      payloadJson: Map<String, dynamic>.from(
        (json['payload_json'] as Map?) ?? const {},
      ),
      queuedAt: (json['queued_at'] ?? '').toString(),
    );
  }
}

class HandoverOfflineQueue {
  static Future<List<QueuedHandoverItem>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kHandoverOfflineQueueKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map>()
          .map((m) => QueuedHandoverItem.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> _saveAll(List<QueuedHandoverItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _kHandoverOfflineQueueKey,
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  static Future<int> enqueue({
    required String bookingId,
    required String mode,
    required HandoverPayload payload,
  }) async {
    final items = (await loadAll()).toList();
    final jsonMap = Map<String, dynamic>.from(payload.toJson());
    jsonMap['offline_queued'] = true;
    items.add(
      QueuedHandoverItem(
        id: '${DateTime.now().microsecondsSinceEpoch}-$bookingId',
        bookingId: bookingId,
        mode: mode,
        payloadJson: jsonMap,
        queuedAt: DateTime.now().toUtc().toIso8601String(),
      ),
    );
    await _saveAll(items);
    return items.length;
  }

  static Future<({int synced, int remaining})> flushAll(
    PoolStationApi api,
  ) async {
    final items = await loadAll();
    if (items.isEmpty) return (synced: 0, remaining: 0);

    final remaining = <QueuedHandoverItem>[];
    var synced = 0;
    for (final item in items) {
      try {
        final payload = HandoverPayload.fromJson(item.payloadJson);
        if (item.mode == 'CHECK_OUT') {
          await api.checkOut(bookingId: item.bookingId, payload: payload);
        } else {
          await api.checkIn(bookingId: item.bookingId, payload: payload);
        }
        synced += 1;
      } catch (_) {
        remaining.add(item);
      }
    }
    await _saveAll(remaining);
    return (synced: synced, remaining: remaining.length);
  }
}
