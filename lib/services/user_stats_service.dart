import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';
import 'connectivity_service.dart';
import 'sync_queue_service.dart';

/// Offline-first service to manage user stats
/// - All reads come from local storage (SharedPreferences)
/// - Writes go to local storage immediately, then sync to Firebase when online
/// - Firebase reads are minimized (only on login, once per 24h max)
class UserStatsService {
  // Singleton pattern
  static final UserStatsService _instance = UserStatsService._internal();
  factory UserStatsService() => _instance;
  UserStatsService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();
  final ConnectivityService _connectivity = ConnectivityService();
  final SyncQueueService _syncQueue = SyncQueueService();

  // Local preference keys
  static const String _keyTotalWordsRead = 'total_words_read';
  static const String _keyTotalStoriesCompleted = 'total_stories_completed';
  static const String _keyStreakDays = 'streak_days';
  static const String _keyLastReadDate = 'last_read_date';
  static const String _keyLanguage = 'selected_language';
  static const String _keyReadingMode = 'reading_mode';
  static const String _keyTutorialCompleted = 'tutorial_completed';

  /// Get reference to user document
  DocumentReference<Map<String, dynamic>>? get _userDoc {
    final uid = _authService.uid;
    if (uid == null) return null;
    return _firestore.collection('users').doc(uid);
  }

  /// Initialize user document on first login (only when online)
  Future<void> initializeUser() async {
    if (_userDoc == null) return;

    // Skip if offline - will sync when online
    if (_connectivity.isOffline) {
      print('📴 Offline - skipping Firebase user init');
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final doc = await _userDoc!.get();

      if (!doc.exists) {
        // Get current local preferences
        final language = prefs.getString(_keyLanguage) ?? 'hi';
        final readingMode = prefs.getString(_keyReadingMode) ?? 'sentence';
        final tutorialCompleted = prefs.getBool(_keyTutorialCompleted) ?? false;
        final totalWordsRead = prefs.getInt(_keyTotalWordsRead) ?? 0;
        final totalStoriesCompleted = prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
        final streakDays = prefs.getInt(_keyStreakDays) ?? 0;
        final lastReadDate = prefs.getString(_keyLastReadDate);

        // Create new user document with all data
        await _userDoc!.set({
          'email': _authService.email,
          'displayName': _authService.displayName,
          'photoUrl': _authService.photoUrl,
          'language': language,
          'readingMode': readingMode,
          'tutorialCompleted': tutorialCompleted,
          'totalWordsRead': totalWordsRead,
          'totalStoriesCompleted': totalStoriesCompleted,
          'streakDays': streakDays,
          'lastReadDate': lastReadDate,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        print('✅ User document created in Firestore');
      } else {
        // Only update profile info (minimal write)
        await _userDoc!.update({
          'email': _authService.email,
          'displayName': _authService.displayName,
          'photoUrl': _authService.photoUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        print('✅ User profile updated');
      }

      await _syncQueue.updateLastSyncTime();
    } catch (e) {
      print('⚠️ Failed to initialize user: $e');
    }
  }

  /// Smart sync - only reads from Firestore if needed (once per 24h)
  /// This minimizes Firebase read costs
  Future<void> smartSyncFromFirestore() async {
    if (_userDoc == null) return;

    // Skip if offline
    if (_connectivity.isOffline) {
      print('📴 Offline - skipping Firestore sync');
      return;
    }

    // Check if we should sync (only once per 24 hours)
    final shouldSync = await _syncQueue.shouldSyncFromFirestore();
    if (!shouldSync) {
      print('⏰ Skipping Firestore read - synced recently');
      return;
    }

    try {
      final doc = await _userDoc!.get();
      if (!doc.exists) return;

      final data = doc.data()!;
      final prefs = await SharedPreferences.getInstance();

      // Sync stats - only if Firestore has higher values
      final localWords = prefs.getInt(_keyTotalWordsRead) ?? 0;
      final firestoreWords = data['totalWordsRead'] ?? 0;
      if (firestoreWords > localWords) {
        await prefs.setInt(_keyTotalWordsRead, firestoreWords);
      }

      final localStories = prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
      final firestoreStories = data['totalStoriesCompleted'] ?? 0;
      if (firestoreStories > localStories) {
        await prefs.setInt(_keyTotalStoriesCompleted, firestoreStories);
      }

      final localStreak = prefs.getInt(_keyStreakDays) ?? 0;
      final firestoreStreak = data['streakDays'] ?? 0;
      if (firestoreStreak > localStreak) {
        await prefs.setInt(_keyStreakDays, firestoreStreak);
      }

      if (data['lastReadDate'] != null) {
        await prefs.setString(_keyLastReadDate, data['lastReadDate']);
      }

      // Sync preferences from cloud
      if (data['language'] != null) {
        await prefs.setString(_keyLanguage, data['language']);
      }
      if (data['readingMode'] != null) {
        await prefs.setString(_keyReadingMode, data['readingMode']);
      }
      if (data['tutorialCompleted'] != null) {
        await prefs.setBool(_keyTutorialCompleted, data['tutorialCompleted']);
      }

      await _syncQueue.updateLastSyncTime();
      print('✅ Synced from Firestore (next sync in 24h)');
    } catch (e) {
      print('⚠️ Failed to sync from Firestore: $e');
    }
  }

  /// Sync pending local changes to Firestore (call when coming online)
  Future<void> syncPendingToFirestore() async {
    if (_userDoc == null) return;
    if (_connectivity.isOffline) return;

    final hasPending = await _syncQueue.hasPendingOperations();
    if (!hasPending) {
      print('✅ No pending operations to sync');
      return;
    }

    try {
      final pendingWords = await _syncQueue.getPendingWordsIncrement();
      final pendingStories = await _syncQueue.getPendingStoriesIncrement();

      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (pendingWords > 0) {
        updates['totalWordsRead'] = FieldValue.increment(pendingWords);
      }
      if (pendingStories > 0) {
        updates['totalStoriesCompleted'] = FieldValue.increment(pendingStories);
      }

      // Also sync current local values for preferences and streak
      final prefs = await SharedPreferences.getInstance();
      updates['streakDays'] = prefs.getInt(_keyStreakDays) ?? 0;
      updates['lastReadDate'] = prefs.getString(_keyLastReadDate);
      updates['language'] = prefs.getString(_keyLanguage) ?? 'hi';
      updates['readingMode'] = prefs.getString(_keyReadingMode) ?? 'sentence';
      updates['tutorialCompleted'] = prefs.getBool(_keyTutorialCompleted) ?? false;

      await _userDoc!.update(updates);

      // Clear pending after successful sync
      await _syncQueue.clearPendingWordsIncrement();
      await _syncQueue.clearPendingStoriesIncrement();
      await _syncQueue.clearQueuedOperations();
      await _syncQueue.updateLastSyncTime();

      print('✅ Synced pending operations to Firestore');
    } catch (e) {
      print('⚠️ Failed to sync pending: $e');
    }
  }

  /// Increment words read - local first, then queue for sync
  Future<void> incrementWordsRead(int count) async {
    // Always update local immediately
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_keyTotalWordsRead) ?? 0;
    await prefs.setInt(_keyTotalWordsRead, current + count);

    if (_connectivity.isOnline && _userDoc != null) {
      // Online: sync immediately (fire and forget)
      try {
        await _userDoc!.update({
          'totalWordsRead': FieldValue.increment(count),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        // Failed to sync - queue for later
        await _syncQueue.queueWordsIncrement(count);
      }
    } else {
      // Offline: queue for later
      await _syncQueue.queueWordsIncrement(count);
    }
  }

  /// Increment stories completed - local first, then queue for sync
  Future<void> incrementStoriesCompleted() async {
    // Always update local immediately
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
    await prefs.setInt(_keyTotalStoriesCompleted, current + 1);

    if (_connectivity.isOnline && _userDoc != null) {
      // Online: sync immediately
      try {
        await _userDoc!.update({
          'totalStoriesCompleted': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        await _syncQueue.queueStoriesIncrement();
      }
    } else {
      await _syncQueue.queueStoriesIncrement();
    }
  }

  /// Update language preference - local first
  Future<void> updateLanguage(String language) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLanguage, language);

    if (_connectivity.isOnline && _userDoc != null) {
      try {
        await _userDoc!.update({
          'language': language,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        await _syncQueue.queueOperation('language', {'value': language});
      }
    } else {
      await _syncQueue.queueOperation('language', {'value': language});
    }
  }

  /// Update reading mode preference - local first
  Future<void> updateReadingMode(String readingMode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyReadingMode, readingMode);

    if (_connectivity.isOnline && _userDoc != null) {
      try {
        await _userDoc!.update({
          'readingMode': readingMode,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        await _syncQueue.queueOperation('readingMode', {'value': readingMode});
      }
    } else {
      await _syncQueue.queueOperation('readingMode', {'value': readingMode});
    }
  }

  /// Mark tutorial as completed - local first
  Future<void> markTutorialCompleted() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyTutorialCompleted, true);

    if (_connectivity.isOnline && _userDoc != null) {
      try {
        await _userDoc!.update({
          'tutorialCompleted': true,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        await _syncQueue.queueOperation('tutorialCompleted', {'value': true});
      }
    } else {
      await _syncQueue.queueOperation('tutorialCompleted', {'value': true});
    }
  }

  /// Sync all local stats to Firestore (call when needed)
  Future<void> syncStatsToFirestore() async {
    if (_userDoc == null || _connectivity.isOffline) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      await _userDoc!.update({
        'totalWordsRead': prefs.getInt(_keyTotalWordsRead) ?? 0,
        'totalStoriesCompleted': prefs.getInt(_keyTotalStoriesCompleted) ?? 0,
        'streakDays': prefs.getInt(_keyStreakDays) ?? 0,
        'lastReadDate': prefs.getString(_keyLastReadDate),
        'language': prefs.getString(_keyLanguage) ?? 'hi',
        'readingMode': prefs.getString(_keyReadingMode) ?? 'sentence',
        'tutorialCompleted': prefs.getBool(_keyTutorialCompleted) ?? false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print('✅ Full stats synced to Firestore');
    } catch (e) {
      print('⚠️ Failed to sync stats: $e');
    }
  }

  // Legacy method for compatibility - now calls smartSyncFromFirestore
  Future<void> syncStatsFromFirestore() async {
    await smartSyncFromFirestore();
  }

  // Legacy method - not used in offline-first, always read from local
  Future<Map<String, dynamic>?> getUserStats() async {
    // Return local stats instead of reading from Firestore
    final prefs = await SharedPreferences.getInstance();
    return {
      'totalWordsRead': prefs.getInt(_keyTotalWordsRead) ?? 0,
      'totalStoriesCompleted': prefs.getInt(_keyTotalStoriesCompleted) ?? 0,
      'streakDays': prefs.getInt(_keyStreakDays) ?? 0,
      'lastReadDate': prefs.getString(_keyLastReadDate),
      'language': prefs.getString(_keyLanguage) ?? 'hi',
      'readingMode': prefs.getString(_keyReadingMode) ?? 'sentence',
      'tutorialCompleted': prefs.getBool(_keyTutorialCompleted) ?? false,
    };
  }

  // Legacy method for compatibility
  Future<void> updateStat(String field, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();

    // Update locally
    if (value is int) {
      await prefs.setInt(field, value);
    } else if (value is String) {
      await prefs.setString(field, value);
    } else if (value is bool) {
      await prefs.setBool(field, value);
    }

    // Sync if online
    if (_connectivity.isOnline && _userDoc != null) {
      try {
        await _userDoc!.update({
          field: value,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        print('⚠️ Failed to update stat: $e');
      }
    }
  }
}
