import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Service to queue sync operations when offline
/// Operations are stored locally and executed when online
class SyncQueueService {
  // Singleton pattern
  static final SyncQueueService _instance = SyncQueueService._internal();
  factory SyncQueueService() => _instance;
  SyncQueueService._internal();

  static const String _keySyncQueue = 'sync_queue';
  static const String _keyLastSyncTime = 'last_sync_time';
  static const String _keyPendingWordsIncrement = 'pending_words_increment';
  static const String _keyPendingStoriesIncrement = 'pending_stories_increment';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  /// Queue a words read increment for later sync
  Future<void> queueWordsIncrement(int count) async {
    final p = await prefs;
    final current = p.getInt(_keyPendingWordsIncrement) ?? 0;
    await p.setInt(_keyPendingWordsIncrement, current + count);
    print('📦 Queued words increment: +$count (total pending: ${current + count})');
  }

  /// Queue a stories completed increment for later sync
  Future<void> queueStoriesIncrement() async {
    final p = await prefs;
    final current = p.getInt(_keyPendingStoriesIncrement) ?? 0;
    await p.setInt(_keyPendingStoriesIncrement, current + 1);
    print('📦 Queued stories increment (total pending: ${current + 1})');
  }

  /// Get pending words to sync
  Future<int> getPendingWordsIncrement() async {
    final p = await prefs;
    return p.getInt(_keyPendingWordsIncrement) ?? 0;
  }

  /// Get pending stories to sync
  Future<int> getPendingStoriesIncrement() async {
    final p = await prefs;
    return p.getInt(_keyPendingStoriesIncrement) ?? 0;
  }

  /// Clear pending words after successful sync
  Future<void> clearPendingWordsIncrement() async {
    final p = await prefs;
    await p.remove(_keyPendingWordsIncrement);
  }

  /// Clear pending stories after successful sync
  Future<void> clearPendingStoriesIncrement() async {
    final p = await prefs;
    await p.remove(_keyPendingStoriesIncrement);
  }

  /// Check if there are pending operations to sync
  Future<bool> hasPendingOperations() async {
    final words = await getPendingWordsIncrement();
    final stories = await getPendingStoriesIncrement();
    return words > 0 || stories > 0;
  }

  /// Get last sync timestamp
  Future<DateTime?> getLastSyncTime() async {
    final p = await prefs;
    final timestamp = p.getInt(_keyLastSyncTime);
    if (timestamp == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(timestamp);
  }

  /// Update last sync timestamp
  Future<void> updateLastSyncTime() async {
    final p = await prefs;
    await p.setInt(_keyLastSyncTime, DateTime.now().millisecondsSinceEpoch);
    print('✅ Updated last sync time');
  }

  /// Check if sync is needed (based on time elapsed)
  /// Only sync if more than 24 hours since last sync
  Future<bool> shouldSyncFromFirestore() async {
    final lastSync = await getLastSyncTime();
    if (lastSync == null) return true; // Never synced before

    final hoursSinceLastSync = DateTime.now().difference(lastSync).inHours;
    // Only sync from Firestore once every 24 hours to minimize reads
    return hoursSinceLastSync >= 24;
  }

  /// Queue a generic operation for later (for preferences sync)
  Future<void> queueOperation(String operationType, Map<String, dynamic> data) async {
    final p = await prefs;
    final queueJson = p.getString(_keySyncQueue) ?? '[]';
    final queue = List<Map<String, dynamic>>.from(jsonDecode(queueJson));

    queue.add({
      'type': operationType,
      'data': data,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });

    await p.setString(_keySyncQueue, jsonEncode(queue));
    print('📦 Queued operation: $operationType');
  }

  /// Get all queued operations
  Future<List<Map<String, dynamic>>> getQueuedOperations() async {
    final p = await prefs;
    final queueJson = p.getString(_keySyncQueue) ?? '[]';
    return List<Map<String, dynamic>>.from(jsonDecode(queueJson));
  }

  /// Clear all queued operations after successful sync
  Future<void> clearQueuedOperations() async {
    final p = await prefs;
    await p.remove(_keySyncQueue);
  }
}
