import 'dart:async' show Timer, TimeoutException;
import 'dart:convert';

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
  static const String _keyHindiWordsRead = 'hindi_words_read';
  static const String _keySanskritWordsRead = 'sanskrit_words_read';
  static const String _keyTotalStoriesCompleted = 'total_stories_completed';
  static const String _keyHindiStoriesCompleted = 'hindi_stories_completed';
  static const String _keySanskritStoriesCompleted =
      'sanskrit_stories_completed';
  static const String _keyStreakDays = 'streak_days';
  static const String _keyHindiStreakDays = 'hindi_streak_days';
  static const String _keySanskritStreakDays = 'sanskrit_streak_days';
  static const String _keyLastReadDate = 'last_read_date';
  static const String _keyHindiLastReadDate = 'hindi_last_read_date';
  static const String _keySanskritLastReadDate = 'sanskrit_last_read_date';
  static const String _keyLanguage = 'selected_language';
  static const String _keyReadingMode = 'reading_mode';
  static const String _keyTutorialCompleted = 'tutorial_completed';
  static const String _keyRecentStories = 'recent_stories';
  static const String _keyReadingProgress = 'reading_progress';
  static const String _keyStoryStars = 'story_stars';
  // Cached profile info to avoid redundant Firebase calls
  static const String _keyCachedEmail = '_cached_email';
  static const String _keyCachedDisplayName = '_cached_display_name';
  static const String _keyCachedPhotoUrl = '_cached_photo_url';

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
      print('👤 initializeUser: Checking Firestore doc...');
      DocumentSnapshot<Map<String, dynamic>>? doc;
      try {
        doc = await _userDoc!.get().timeout(
          const Duration(seconds: 5), // Reduced timeout for better UX
          onTimeout: () {
            print('⚠️ Firestore get() timed out after 5s - continuing with local data');
            return throw TimeoutException('Firestore get() timed out');
          },
        );
      } catch (e) {
        if (e is TimeoutException) {
          // If timed out, treat as offline/unavailable and continue with local data
          // Don't throw, just return to let app proceed
          print('⚠️ Timeout in initializeUser - treating as offline');
          return;
        }
        rethrow;
      }

      if (!doc.exists) {
        print('👤 initializeUser: Doc does not exist, creating new default...');
        // Get current local preferences
        final language = prefs.getString(_keyLanguage) ?? 'hi';
        final readingMode = prefs.getString(_keyReadingMode) ?? 'sentence';
        final tutorialCompleted = prefs.getBool(_keyTutorialCompleted) ?? false;
        final totalWordsRead = prefs.getInt(_keyTotalWordsRead) ?? 0;
        final totalStoriesCompleted =
            prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
        final streakDays = prefs.getInt(_keyStreakDays) ?? 0;
        final lastReadDate = prefs.getString(_keyLastReadDate);

        // Get language-specific counts
        final hindiWords = prefs.getInt(_keyHindiWordsRead) ?? 0;
        final sanskritWords = prefs.getInt(_keySanskritWordsRead) ?? 0;
        final hindiStories = prefs.getInt(_keyHindiStoriesCompleted) ?? 0;
        final sanskritStories = prefs.getInt(_keySanskritStoriesCompleted) ?? 0;
        final hindiStreak = prefs.getInt(_keyHindiStreakDays) ?? 0;
        final sanskritStreak = prefs.getInt(_keySanskritStreakDays) ?? 0;
        final hindiLastRead = prefs.getString(_keyHindiLastReadDate);
        final sanskritLastRead = prefs.getString(_keySanskritLastReadDate);
        final recentStoriesJson = prefs.getString(_keyRecentStories);
        final progressJson = prefs.getString(_keyReadingProgress);
        final storyStarsJson = prefs.getString(_keyStoryStars);

        // Create new user document with all data
        final userData = {
          'email': _authService.email,
          'displayName': _authService.displayName,
          'photoUrl': _authService.photoUrl,
          'language': language,
          'readingMode': readingMode,
          'tutorialCompleted': tutorialCompleted,
          'totalWordsRead': totalWordsRead,
          'hindiWordsRead': hindiWords,
          'sanskritWordsRead': sanskritWords,
          'totalStoriesCompleted': totalStoriesCompleted,
          'hindiStoriesCompleted': hindiStories,
          'sanskritStoriesCompleted': sanskritStories,
          'streakDays': streakDays,
          'hindiStreakDays': hindiStreak,
          'sanskritStreakDays': sanskritStreak,
          'lastReadDate': lastReadDate,
          'hindiLastReadDate': hindiLastRead,
          'sanskritLastReadDate': sanskritLastRead,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        };

        if (recentStoriesJson != null) {
          userData['recentStories'] = jsonDecode(recentStoriesJson);
        }
        if (progressJson != null) {
          userData['readingProgress'] = jsonDecode(progressJson);
        }
        if (storyStarsJson != null) {
          userData['storyStars'] = jsonDecode(storyStarsJson);
        }

        await _userDoc!.set(userData);
        // Cache profile info for future comparison
        if (_authService.email != null) {
          await prefs.setString(_keyCachedEmail, _authService.email!);
        }
        if (_authService.displayName != null) {
          await prefs.setString(_keyCachedDisplayName, _authService.displayName!);
        }
        if (_authService.photoUrl != null) {
          await prefs.setString(_keyCachedPhotoUrl, _authService.photoUrl!);
        }
        print('✅ User document created in Firestore with defaults');
      } else {
        // Restore local data if this is a fresh install (local tutorial flag missing)
        // or if explicitly requested (we can rely on critical flags being missing)
        // This fixes the issue where reinstalling the app shows tutorial again despite having an account
        if (!prefs.containsKey(_keyTutorialCompleted)) {
          print(
              '🔄 initializeUser: Fresh install detected! Restoring user data from Firestore...');
          final data = doc.data();

          if (data != null) {
            // Restore basics
            if (data['tutorialCompleted'] != null) {
              await prefs.setBool(
                  _keyTutorialCompleted, data['tutorialCompleted']);
            }
            if (data['language'] != null) {
              await prefs.setString(_keyLanguage, data['language']);
            }
            if (data['readingMode'] != null) {
              await prefs.setString(_keyReadingMode, data['readingMode']);
            }

            // Restore Stats
            await prefs.setInt(_keyTotalWordsRead, data['totalWordsRead'] ?? 0);
            await prefs.setInt(_keyHindiWordsRead, data['hindiWordsRead'] ?? 0);
            await prefs.setInt(
                _keySanskritWordsRead, data['sanskritWordsRead'] ?? 0);

            await prefs.setInt(
                _keyTotalStoriesCompleted, data['totalStoriesCompleted'] ?? 0);
            await prefs.setInt(
                _keyHindiStoriesCompleted, data['hindiStoriesCompleted'] ?? 0);
            await prefs.setInt(_keySanskritStoriesCompleted,
                data['sanskritStoriesCompleted'] ?? 0);

            await prefs.setInt(_keyStreakDays, data['streakDays'] ?? 0);
            await prefs.setInt(
                _keyHindiStreakDays, data['hindiStreakDays'] ?? 0);
            await prefs.setInt(
                _keySanskritStreakDays, data['sanskritStreakDays'] ?? 0);

            if (data['lastReadDate'] != null) {
              await prefs.setString(_keyLastReadDate, data['lastReadDate']);
            }
            if (data['hindiLastReadDate'] != null) {
              await prefs.setString(
                  _keyHindiLastReadDate, data['hindiLastReadDate']);
            }
            if (data['sanskritLastReadDate'] != null) {
              await prefs.setString(
                  _keySanskritLastReadDate, data['sanskritLastReadDate']);
            }

            // Restore complex objects
            if (data['recentStories'] != null) {
              await prefs.setString(
                  _keyRecentStories, jsonEncode(data['recentStories']));
            }
            if (data['readingProgress'] != null) {
              await prefs.setString(
                  _keyReadingProgress, jsonEncode(data['readingProgress']));
            }
            if (data['storyStars'] != null) {
              await prefs.setString(
                  _keyStoryStars, jsonEncode(data['storyStars']));
            }

            // Mark sync as done recently to avoid immediate double-sync
            await _syncQueue.updateLastSyncTime();
            print('✅ User data restored from Firestore');
          }
        }

        print('👤 initializeUser: Doc exists, checking if profile changed...');
        // Check if profile info changed before making Firebase call
        final cachedEmail = prefs.getString(_keyCachedEmail);
        final cachedDisplayName = prefs.getString(_keyCachedDisplayName);
        final cachedPhotoUrl = prefs.getString(_keyCachedPhotoUrl);

        final currentEmail = _authService.email;
        final currentDisplayName = _authService.displayName;
        final currentPhotoUrl = _authService.photoUrl;

        final profileChanged = cachedEmail != currentEmail ||
            cachedDisplayName != currentDisplayName ||
            cachedPhotoUrl != currentPhotoUrl;

        if (profileChanged) {
          // Only update profile info if it changed (minimal write)
          await _userDoc!.update({
            'email': currentEmail,
            'displayName': currentDisplayName,
            'photoUrl': currentPhotoUrl,
            'updatedAt': FieldValue.serverTimestamp(),
          });
          // Cache the new profile info locally
          if (currentEmail != null) {
            await prefs.setString(_keyCachedEmail, currentEmail);
          }
          if (currentDisplayName != null) {
            await prefs.setString(_keyCachedDisplayName, currentDisplayName);
          }
          if (currentPhotoUrl != null) {
            await prefs.setString(_keyCachedPhotoUrl, currentPhotoUrl);
          }
          print('✅ User profile updated (changed)');
        } else {
          print('✅ User profile unchanged, skipping Firebase update');
        }
      }
    } catch (e, stack) {
      print('⚠️ Failed to initialize user: $e');
      print(stack);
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
      DocumentSnapshot<Map<String, dynamic>>? doc;
      try {
        doc = await _userDoc!.get().timeout(
          const Duration(seconds: 5), // Reduced timeout
          onTimeout: () {
            print('⚠️ Firestore smartSync get() timed out after 5s');
            return throw TimeoutException('Firestore smartSync get() timed out');
          },
        );
      } catch (e) {
        if (e is TimeoutException) {
          print('⚠️ Timeout in smartSync - skipping sync');
          return;
        }
        rethrow;
      }
      if (!doc.exists) {
        print('⚠️ smartSyncFromFirestore: User doc does not exist!');
        return;
      }

      final data = doc.data()!;
      final prefs = await SharedPreferences.getInstance();

      // Sync stats - only if Firestore has higher values
      final localWords = prefs.getInt(_keyTotalWordsRead) ?? 0;
      final firestoreWords = data['totalWordsRead'] ?? 0;
      if (firestoreWords > localWords) {
        await prefs.setInt(_keyTotalWordsRead, firestoreWords);
      }

      // Sync language-specific word counts - only if Firestore has higher values
      final localHindiWords = prefs.getInt(_keyHindiWordsRead) ?? 0;
      final firestoreHindiWords = data['hindiWordsRead'] ?? 0;
      if (firestoreHindiWords > localHindiWords) {
        await prefs.setInt(_keyHindiWordsRead, firestoreHindiWords);
      }

      final localSanskritWords = prefs.getInt(_keySanskritWordsRead) ?? 0;
      final firestoreSanskritWords = data['sanskritWordsRead'] ?? 0;
      if (firestoreSanskritWords > localSanskritWords) {
        await prefs.setInt(_keySanskritWordsRead, firestoreSanskritWords);
      }

      // Sync recent stories
      if (data['recentStories'] != null) {
        await prefs.setString(
            _keyRecentStories, jsonEncode(data['recentStories']));
      }

      // Sync reading progress
      if (data['readingProgress'] != null) {
        await prefs.setString(
            _keyReadingProgress, jsonEncode(data['readingProgress']));
      }

      // Merge story stars (take max per story so we never lose earned stars)
      if (data['storyStars'] != null) {
        final firestoreStars = data['storyStars'] as Map<String, dynamic>?;
        if (firestoreStars != null && firestoreStars.isNotEmpty) {
          final localJson = prefs.getString(_keyStoryStars);
          Map<String, dynamic> local = {};
          if (localJson != null) {
            try {
              local = jsonDecode(localJson) as Map<String, dynamic>;
            } catch (_) {}
          }
          final merged = <String, int>{};
          for (final k in {...local.keys, ...firestoreStars.keys}) {
            final a = (local[k] as num?)?.toInt() ?? 0;
            final b = (firestoreStars[k] as num?)?.toInt() ?? 0;
            merged[k] = a > b ? a : b;
          }
          await prefs.setString(_keyStoryStars, jsonEncode(merged));
        }
      }

      final localStories = prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
      final firestoreStories = data['totalStoriesCompleted'] ?? 0;
      if (firestoreStories > localStories) {
        await prefs.setInt(_keyTotalStoriesCompleted, firestoreStories);
      }

      // Sync language-specific stories - only if Firestore has higher values
      final localHindiStories = prefs.getInt(_keyHindiStoriesCompleted) ?? 0;
      final firestoreHindiStories = data['hindiStoriesCompleted'] ?? 0;
      if (firestoreHindiStories > localHindiStories) {
        await prefs.setInt(_keyHindiStoriesCompleted, firestoreHindiStories);
      }

      final localSanskritStories =
          prefs.getInt(_keySanskritStoriesCompleted) ?? 0;
      final firestoreSanskritStories = data['sanskritStoriesCompleted'] ?? 0;
      if (firestoreSanskritStories > localSanskritStories) {
        await prefs.setInt(
            _keySanskritStoriesCompleted, firestoreSanskritStories);
      }

      final localStreak = prefs.getInt(_keyStreakDays) ?? 0;
      final firestoreStreak = data['streakDays'] ?? 0;
      if (firestoreStreak > localStreak) {
        await prefs.setInt(_keyStreakDays, firestoreStreak);
      }

      // Sync language-specific streaks - only if Firestore has higher values
      final localHindiStreak = prefs.getInt(_keyHindiStreakDays) ?? 0;
      final firestoreHindiStreak = data['hindiStreakDays'] ?? 0;
      if (firestoreHindiStreak > localHindiStreak) {
        await prefs.setInt(_keyHindiStreakDays, firestoreHindiStreak);
      }

      final localSanskritStreak = prefs.getInt(_keySanskritStreakDays) ?? 0;
      final firestoreSanskritStreak = data['sanskritStreakDays'] ?? 0;
      if (firestoreSanskritStreak > localSanskritStreak) {
        await prefs.setInt(_keySanskritStreakDays, firestoreSanskritStreak);
      }

      if (data['lastReadDate'] != null) {
        await prefs.setString(_keyLastReadDate, data['lastReadDate']);
      }

      // Sync language-specific last read dates
      if (data['hindiLastReadDate'] != null) {
        await prefs.setString(_keyHindiLastReadDate, data['hindiLastReadDate']);
      }
      if (data['sanskritLastReadDate'] != null) {
        await prefs.setString(
            _keySanskritLastReadDate, data['sanskritLastReadDate']);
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
      updates['tutorialCompleted'] =
          prefs.getBool(_keyTutorialCompleted) ?? false;

      // Sync language-specific word counts
      updates['hindiWordsRead'] = prefs.getInt(_keyHindiWordsRead) ?? 0;
      updates['sanskritWordsRead'] = prefs.getInt(_keySanskritWordsRead) ?? 0;

      // Sync recent stories and progress
      final recentStoriesJson = prefs.getString(_keyRecentStories);
      if (recentStoriesJson != null) {
        updates['recentStories'] = jsonDecode(recentStoriesJson);
      }
      final progressJson = prefs.getString(_keyReadingProgress);
      if (progressJson != null) {
        updates['readingProgress'] = jsonDecode(progressJson);
      }
      final storyStarsJson = prefs.getString(_keyStoryStars);
      if (storyStarsJson != null) {
        try {
          updates['storyStars'] = jsonDecode(storyStarsJson);
        } catch (_) {}
      }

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
  /// [language] should be 'hindi' or 'sanskrit'
  Future<void> incrementWordsRead(int count, {String? language}) async {
    // Always update local immediately
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_keyTotalWordsRead) ?? 0;
    await prefs.setInt(_keyTotalWordsRead, current + count);

    // Track language-specific counts
    if (language != null) {
      if (language == 'hindi' || language == 'hi') {
        final currentHindi = prefs.getInt(_keyHindiWordsRead) ?? 0;
        await prefs.setInt(_keyHindiWordsRead, currentHindi + count);
      } else if (language == 'sanskrit' || language == 'sa') {
        final currentSanskrit = prefs.getInt(_keySanskritWordsRead) ?? 0;
        await prefs.setInt(_keySanskritWordsRead, currentSanskrit + count);
      }
    }

    // Batch update to Firebase (minimize operations)
    await _batchUpdateStats();
  }

  /// Track story reading - adds to recent stories and updates progress
  /// [storyId] - story identifier
  /// [language] - 'hindi' or 'sanskrit'
  /// [wordPosition] - current word position (0-based index)
  /// [isCompleted] - whether story was completed
  /// [wordScores] - map of word index to score (0.0-1.0), for tracking correct/incorrect words
  Future<void> trackStoryReading({
    required String storyId,
    required String language,
    int? wordPosition,
    bool isCompleted = false,
    Map<int, double>? wordScores,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toIso8601String();

    // Update recent stories (keep last 20)
    final recentStoriesJson = prefs.getString(_keyRecentStories);
    List<Map<String, dynamic>> recentStories = [];
    if (recentStoriesJson != null) {
      try {
        final decoded = jsonDecode(recentStoriesJson) as List;
        recentStories = decoded.cast<Map<String, dynamic>>();
      } catch (e) {
        print('⚠️ Error parsing recent stories: $e');
      }
    }

    // Remove existing entry for this story (if any)
    recentStories.removeWhere((s) => s['storyId'] == storyId);

    // Add to front
    recentStories.insert(0, {
      'storyId': storyId,
      'language': language,
      'timestamp': now,
      'isCompleted': isCompleted,
    });

    // Keep only last 20
    if (recentStories.length > 20) {
      recentStories = recentStories.sublist(0, 20);
    }

    await prefs.setString(_keyRecentStories, jsonEncode(recentStories));

    // Update reading progress
    if (wordPosition != null) {
      final progressJson = prefs.getString(_keyReadingProgress);
      Map<String, dynamic> progress = {};
      if (progressJson != null) {
        try {
          progress = jsonDecode(progressJson) as Map<String, dynamic>;
        } catch (e) {
          print('⚠️ Error parsing reading progress: $e');
        }
      }

      progress[storyId] = {
        'wordPosition': wordPosition,
        'language': language,
        'lastUpdated': now,
        'isCompleted': isCompleted,
        if (wordScores != null && wordScores.isNotEmpty)
          'wordScores': wordScores.map((k, v) => MapEntry(k.toString(), v)),
      };

      await prefs.setString(_keyReadingProgress, jsonEncode(progress));
    }

    // Batch update to Firebase
    await _batchUpdateStats();
  }

  /// Get recent stories (last 20)
  Future<List<Map<String, dynamic>>> getRecentStories() async {
    final prefs = await SharedPreferences.getInstance();
    final recentStoriesJson = prefs.getString(_keyRecentStories);
    if (recentStoriesJson == null) return [];

    try {
      final decoded = jsonDecode(recentStoriesJson) as List;
      return decoded.cast<Map<String, dynamic>>();
    } catch (e) {
      print('⚠️ Error parsing recent stories: $e');
      return [];
    }
  }

  /// Get reading progress for a story
  Future<Map<String, dynamic>?> getStoryProgress(String storyId) async {
    final prefs = await SharedPreferences.getInstance();
    final progressJson = prefs.getString(_keyReadingProgress);
    if (progressJson == null) return null;

    try {
      final progress = jsonDecode(progressJson) as Map<String, dynamic>;
      return progress[storyId] as Map<String, dynamic>?;
    } catch (e) {
      print('⚠️ Error parsing reading progress: $e');
      return null;
    }
  }

  /// Set stars earned for a story (1–3). Keeps the best score when re-reading.
  /// Stars are never reset; only day streaks can reset in the app.
  Future<void> setStoryStars(String storyId, int stars) async {
    if (stars < 1 || stars > 3) return;
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_keyStoryStars);
    Map<String, dynamic> map = {};
    if (json != null) {
      try {
        map = jsonDecode(json) as Map<String, dynamic>;
      } catch (e) {
        print('⚠️ Error parsing story stars: $e');
      }
    }
    final current = (map[storyId] as num?)?.toInt() ?? 0;
    map[storyId] = current > stars ? current : stars;
    await prefs.setString(_keyStoryStars, jsonEncode(map));
    await _batchUpdateStats();
  }

  /// Get stars earned for a story (1–3, or null if never completed with stars).
  Future<int?> getStoryStars(String storyId) async {
    final map = await getStoryStarsMap();
    return map[storyId];
  }

  /// Get all story stars. Used to show stars on story cards.
  Future<Map<String, int>> getStoryStarsMap() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_keyStoryStars);
    if (json == null) return {};
    try {
      final decoded = jsonDecode(json) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (e) {
      print('⚠️ Error parsing story stars: $e');
      return {};
    }
  }

  /// Get language-specific word counts
  Future<Map<String, int>> getLanguageWordCounts() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'hindi': prefs.getInt(_keyHindiWordsRead) ?? 0,
      'sanskrit': prefs.getInt(_keySanskritWordsRead) ?? 0,
      'total': prefs.getInt(_keyTotalWordsRead) ?? 0,
    };
  }

  /// Get all language-specific stats (words, stories, streaks)
  Future<Map<String, dynamic>> getLanguageStats() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      'hindi': {
        'wordsRead': prefs.getInt(_keyHindiWordsRead) ?? 0,
        'storiesCompleted': prefs.getInt(_keyHindiStoriesCompleted) ?? 0,
        'streakDays': prefs.getInt(_keyHindiStreakDays) ?? 0,
        'lastReadDate': prefs.getString(_keyHindiLastReadDate),
      },
      'sanskrit': {
        'wordsRead': prefs.getInt(_keySanskritWordsRead) ?? 0,
        'storiesCompleted': prefs.getInt(_keySanskritStoriesCompleted) ?? 0,
        'streakDays': prefs.getInt(_keySanskritStreakDays) ?? 0,
        'lastReadDate': prefs.getString(_keySanskritLastReadDate),
      },
      'total': {
        'wordsRead': prefs.getInt(_keyTotalWordsRead) ?? 0,
        'storiesCompleted': prefs.getInt(_keyTotalStoriesCompleted) ?? 0,
        'streakDays': prefs.getInt(_keyStreakDays) ?? 0,
        'lastReadDate': prefs.getString(_keyLastReadDate),
      },
    };
  }

  /// Batch update stats to Firebase (minimizes operations)
  /// Uses a debounce mechanism to batch multiple updates
  Timer? _batchUpdateTimer;
  static const Duration _batchUpdateDelay = Duration(seconds: 5);

  Future<void> _batchUpdateStats() async {
    // Cancel existing timer
    _batchUpdateTimer?.cancel();

    // Schedule batch update
    _batchUpdateTimer = Timer(_batchUpdateDelay, () async {
      await _performBatchUpdate();
    });
  }

  Future<void> _performBatchUpdate() async {
    if (_userDoc == null || _connectivity.isOffline) {
      // Queue for later if offline
      final prefs = await SharedPreferences.getInstance();
      final pendingWords = (prefs.getInt(_keyTotalWordsRead) ?? 0) -
          (prefs.getInt('_last_synced_words') ?? 0);
      if (pendingWords > 0) {
        await _syncQueue.queueWordsIncrement(pendingWords);
      }
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final updates = <String, dynamic>{
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Get current values
      final totalWords = prefs.getInt(_keyTotalWordsRead) ?? 0;
      final hindiWords = prefs.getInt(_keyHindiWordsRead) ?? 0;
      final sanskritWords = prefs.getInt(_keySanskritWordsRead) ?? 0;
      final lastSyncedWords = prefs.getInt('_last_synced_words') ?? 0;

      // Only update if changed
      if (totalWords > lastSyncedWords) {
        final increment = totalWords - lastSyncedWords;
        updates['totalWordsRead'] = FieldValue.increment(increment);
        updates['hindiWordsRead'] = hindiWords;
        updates['sanskritWordsRead'] = sanskritWords;
        await prefs.setInt('_last_synced_words', totalWords);
      }

      // Sync recent stories and progress (only if changed)
      final recentStoriesJson = prefs.getString(_keyRecentStories);
      if (recentStoriesJson != null) {
        updates['recentStories'] = jsonDecode(recentStoriesJson);
      }

      final progressJson = prefs.getString(_keyReadingProgress);
      if (progressJson != null) {
        updates['readingProgress'] = jsonDecode(progressJson);
      }

      final storyStarsJson = prefs.getString(_keyStoryStars);
      if (storyStarsJson != null) {
        try {
          updates['storyStars'] = jsonDecode(storyStarsJson);
        } catch (_) {}
      }

      // Sync other stats
      updates['totalStoriesCompleted'] =
          prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
      updates['hindiStoriesCompleted'] =
          prefs.getInt(_keyHindiStoriesCompleted) ?? 0;
      updates['sanskritStoriesCompleted'] =
          prefs.getInt(_keySanskritStoriesCompleted) ?? 0;
      updates['streakDays'] = prefs.getInt(_keyStreakDays) ?? 0;
      updates['hindiStreakDays'] = prefs.getInt(_keyHindiStreakDays) ?? 0;
      updates['sanskritStreakDays'] = prefs.getInt(_keySanskritStreakDays) ?? 0;
      updates['lastReadDate'] = prefs.getString(_keyLastReadDate);
      updates['hindiLastReadDate'] = prefs.getString(_keyHindiLastReadDate);
      updates['sanskritLastReadDate'] =
          prefs.getString(_keySanskritLastReadDate);
      updates['language'] = prefs.getString(_keyLanguage) ?? 'hi';
      updates['readingMode'] = prefs.getString(_keyReadingMode) ?? 'sentence';
      updates['tutorialCompleted'] =
          prefs.getBool(_keyTutorialCompleted) ?? false;

      // Single batch update
      await _userDoc!.update(updates);
      print('✅ Batched stats synced to Firestore');
    } catch (e) {
      print('⚠️ Failed to batch update: $e');
      // Queue for later
      final prefs = await SharedPreferences.getInstance();
      final pendingWords = (prefs.getInt(_keyTotalWordsRead) ?? 0) -
          (prefs.getInt('_last_synced_words') ?? 0);
      if (pendingWords > 0) {
        await _syncQueue.queueWordsIncrement(pendingWords);
      }
    }
  }

  /// Increment stories completed - local first, then queue for sync
  /// [language] should be 'hindi' or 'sanskrit'
  Future<void> incrementStoriesCompleted({String? language}) async {
    // Always update local immediately
    final prefs = await SharedPreferences.getInstance();
    final current = prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
    await prefs.setInt(_keyTotalStoriesCompleted, current + 1);

    // Track language-specific story completions
    if (language != null) {
      if (language == 'hindi' || language == 'hi') {
        final currentHindi = prefs.getInt(_keyHindiStoriesCompleted) ?? 0;
        await prefs.setInt(_keyHindiStoriesCompleted, currentHindi + 1);
        // Update Hindi streak
        await _updateLanguageStreak('hindi', prefs);
      } else if (language == 'sanskrit' || language == 'sa') {
        final currentSanskrit = prefs.getInt(_keySanskritStoriesCompleted) ?? 0;
        await prefs.setInt(_keySanskritStoriesCompleted, currentSanskrit + 1);
        // Update Sanskrit streak
        await _updateLanguageStreak('sanskrit', prefs);
      }
    }

    // Batch update to Firebase
    await _batchUpdateStats();
  }

  /// Update streak for a specific language
  Future<void> _updateLanguageStreak(
      String language, SharedPreferences prefs) async {
    final streakKey =
        language == 'hindi' ? _keyHindiStreakDays : _keySanskritStreakDays;
    final lastReadKey =
        language == 'hindi' ? _keyHindiLastReadDate : _keySanskritLastReadDate;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final lastReadString = prefs.getString(lastReadKey);

    if (lastReadString == null) {
      // First time reading in this language
      await prefs.setInt(streakKey, 1);
      await prefs.setString(lastReadKey, today.toIso8601String());
      return;
    }

    final lastRead = DateTime.parse(lastReadString);
    final lastReadDate = DateTime(lastRead.year, lastRead.month, lastRead.day);
    final difference = today.difference(lastReadDate).inDays;

    if (difference == 0) {
      // Same day, no change
      return;
    } else if (difference == 1) {
      // Consecutive day, increment streak
      final currentStreak = prefs.getInt(streakKey) ?? 0;
      await prefs.setInt(streakKey, currentStreak + 1);
      await prefs.setString(lastReadKey, today.toIso8601String());
    } else {
      // Streak broken, reset to 1
      await prefs.setInt(streakKey, 1);
      await prefs.setString(lastReadKey, today.toIso8601String());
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
      final updates = <String, dynamic>{
        'totalWordsRead': prefs.getInt(_keyTotalWordsRead) ?? 0,
        'hindiWordsRead': prefs.getInt(_keyHindiWordsRead) ?? 0,
        'sanskritWordsRead': prefs.getInt(_keySanskritWordsRead) ?? 0,
        'totalStoriesCompleted': prefs.getInt(_keyTotalStoriesCompleted) ?? 0,
        'hindiStoriesCompleted': prefs.getInt(_keyHindiStoriesCompleted) ?? 0,
        'sanskritStoriesCompleted':
            prefs.getInt(_keySanskritStoriesCompleted) ?? 0,
        'streakDays': prefs.getInt(_keyStreakDays) ?? 0,
        'hindiStreakDays': prefs.getInt(_keyHindiStreakDays) ?? 0,
        'sanskritStreakDays': prefs.getInt(_keySanskritStreakDays) ?? 0,
        'lastReadDate': prefs.getString(_keyLastReadDate),
        'hindiLastReadDate': prefs.getString(_keyHindiLastReadDate),
        'sanskritLastReadDate': prefs.getString(_keySanskritLastReadDate),
        'language': prefs.getString(_keyLanguage) ?? 'hi',
        'readingMode': prefs.getString(_keyReadingMode) ?? 'sentence',
        'tutorialCompleted': prefs.getBool(_keyTutorialCompleted) ?? false,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      final storyStarsJson = prefs.getString(_keyStoryStars);
      if (storyStarsJson != null) {
        try {
          updates['storyStars'] = jsonDecode(storyStarsJson);
        } catch (_) {}
      }
      await _userDoc!.update(updates);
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
      'hindiWordsRead': prefs.getInt(_keyHindiWordsRead) ?? 0,
      'sanskritWordsRead': prefs.getInt(_keySanskritWordsRead) ?? 0,
      'totalStoriesCompleted': prefs.getInt(_keyTotalStoriesCompleted) ?? 0,
      'hindiStoriesCompleted': prefs.getInt(_keyHindiStoriesCompleted) ?? 0,
      'sanskritStoriesCompleted':
          prefs.getInt(_keySanskritStoriesCompleted) ?? 0,
      'streakDays': prefs.getInt(_keyStreakDays) ?? 0,
      'hindiStreakDays': prefs.getInt(_keyHindiStreakDays) ?? 0,
      'sanskritStreakDays': prefs.getInt(_keySanskritStreakDays) ?? 0,
      'lastReadDate': prefs.getString(_keyLastReadDate),
      'hindiLastReadDate': prefs.getString(_keyHindiLastReadDate),
      'sanskritLastReadDate': prefs.getString(_keySanskritLastReadDate),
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

  /// Delete user account and all associated data
  /// This permanently deletes:
  /// - Firestore user document
  /// - All local preferences
  /// - Firebase Auth account
  Future<bool> deleteAccount() async {
    try {
      // 1. Delete Firestore document
      if (_userDoc != null && _connectivity.isOnline) {
        await _userDoc!.delete();
        print('✅ Firestore user document deleted');
      }

      // 2. Clear all local preferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      print('✅ Local preferences cleared');

      // 3. Delete Firebase Auth account
      await _authService.deleteAccount();
      print('✅ Firebase Auth account deleted');

      return true;
    } catch (e) {
      print('⚠️ Failed to delete account: $e');
      return false;
    }
  }

  /// Clear all local stats (used for testing or reset)
  Future<void> clearAllLocalStats() async {
    final prefs = await SharedPreferences.getInstance();

    // Clear all stats keys
    await prefs.remove(_keyTotalWordsRead);
    await prefs.remove(_keyHindiWordsRead);
    await prefs.remove(_keySanskritWordsRead);
    await prefs.remove(_keyTotalStoriesCompleted);
    await prefs.remove(_keyHindiStoriesCompleted);
    await prefs.remove(_keySanskritStoriesCompleted);
    await prefs.remove(_keyStreakDays);
    await prefs.remove(_keyHindiStreakDays);
    await prefs.remove(_keySanskritStreakDays);
    await prefs.remove(_keyLastReadDate);
    await prefs.remove(_keyHindiLastReadDate);
    await prefs.remove(_keySanskritLastReadDate);
    await prefs.remove(_keyRecentStories);
    await prefs.remove(_keyReadingProgress);
    await prefs.remove(_keyStoryStars);
    await prefs.remove('_last_synced_words');
    // Clear cached profile info
    await prefs.remove(_keyCachedEmail);
    await prefs.remove(_keyCachedDisplayName);
    await prefs.remove(_keyCachedPhotoUrl);

    print('✅ All local stats cleared');
  }
}
