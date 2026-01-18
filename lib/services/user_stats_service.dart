import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_service.dart';

/// Service to manage user stats in Firestore
class UserStatsService {
  // Singleton pattern
  static final UserStatsService _instance = UserStatsService._internal();
  factory UserStatsService() => _instance;
  UserStatsService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  // Local preference keys (same as PreferencesService/LanguageService)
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

  /// Initialize user document on first login
  Future<void> initializeUser() async {
    if (_userDoc == null) return;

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
          // User profile
          'email': _authService.email,
          'displayName': _authService.displayName,
          'photoUrl': _authService.photoUrl,

          // Preferences
          'language': language,
          'readingMode': readingMode,
          'tutorialCompleted': tutorialCompleted,

          // Stats
          'totalWordsRead': totalWordsRead,
          'totalStoriesCompleted': totalStoriesCompleted,
          'streakDays': streakDays,
          'lastReadDate': lastReadDate,

          // Timestamps
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        print('✅ User document created in Firestore');
      } else {
        // Update profile info and last login
        await _userDoc!.update({
          'email': _authService.email,
          'displayName': _authService.displayName,
          'photoUrl': _authService.photoUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        print('✅ User document updated');
      }
    } catch (e) {
      print('⚠️ Failed to initialize user: $e');
    }
  }

  /// Sync local stats and preferences to Firestore
  Future<void> syncStatsToFirestore() async {
    if (_userDoc == null) return;

    try {
      final prefs = await SharedPreferences.getInstance();

      // Stats
      final totalWordsRead = prefs.getInt(_keyTotalWordsRead) ?? 0;
      final totalStoriesCompleted = prefs.getInt(_keyTotalStoriesCompleted) ?? 0;
      final streakDays = prefs.getInt(_keyStreakDays) ?? 0;
      final lastReadDate = prefs.getString(_keyLastReadDate);

      // Preferences
      final language = prefs.getString(_keyLanguage) ?? 'hi';
      final readingMode = prefs.getString(_keyReadingMode) ?? 'sentence';
      final tutorialCompleted = prefs.getBool(_keyTutorialCompleted) ?? false;

      await _userDoc!.update({
        // Stats
        'totalWordsRead': totalWordsRead,
        'totalStoriesCompleted': totalStoriesCompleted,
        'streakDays': streakDays,
        'lastReadDate': lastReadDate,

        // Preferences
        'language': language,
        'readingMode': readingMode,
        'tutorialCompleted': tutorialCompleted,

        'updatedAt': FieldValue.serverTimestamp(),
      });

      print('✅ Stats & preferences synced to Firestore');
    } catch (e) {
      print('⚠️ Failed to sync stats: $e');
    }
  }

  /// Load stats and preferences from Firestore to local (call on app start after login)
  Future<void> syncStatsFromFirestore() async {
    if (_userDoc == null) return;

    try {
      final doc = await _userDoc!.get();
      if (!doc.exists) return;

      final data = doc.data()!;
      final prefs = await SharedPreferences.getInstance();

      // Sync stats - only if Firestore has higher values (to not lose progress)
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

      // Sync preferences - use Firestore values (cloud is source of truth for settings)
      if (data['language'] != null) {
        await prefs.setString(_keyLanguage, data['language']);
      }

      if (data['readingMode'] != null) {
        await prefs.setString(_keyReadingMode, data['readingMode']);
      }

      if (data['tutorialCompleted'] != null) {
        await prefs.setBool(_keyTutorialCompleted, data['tutorialCompleted']);
      }

      print('✅ Stats & preferences loaded from Firestore');
    } catch (e) {
      print('⚠️ Failed to load from Firestore: $e');
    }
  }

  /// Get user stats from Firestore
  Future<Map<String, dynamic>?> getUserStats() async {
    if (_userDoc == null) return null;

    try {
      final doc = await _userDoc!.get();
      return doc.data();
    } catch (e) {
      print('⚠️ Failed to get user stats: $e');
      return null;
    }
  }

  /// Update specific stat
  Future<void> updateStat(String field, dynamic value) async {
    if (_userDoc == null) return;

    try {
      await _userDoc!.update({
        field: value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('⚠️ Failed to update stat: $e');
    }
  }

  /// Increment words read
  Future<void> incrementWordsRead(int count) async {
    if (_userDoc == null) return;

    try {
      await _userDoc!.update({
        'totalWordsRead': FieldValue.increment(count),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('⚠️ Failed to increment words: $e');
    }
  }

  /// Increment stories completed
  Future<void> incrementStoriesCompleted() async {
    if (_userDoc == null) return;

    try {
      await _userDoc!.update({
        'totalStoriesCompleted': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('⚠️ Failed to increment stories: $e');
    }
  }

  /// Update language preference in Firestore
  Future<void> updateLanguage(String language) async {
    if (_userDoc == null) return;

    try {
      await _userDoc!.update({
        'language': language,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print('✅ Language updated in Firestore: $language');
    } catch (e) {
      print('⚠️ Failed to update language: $e');
    }
  }

  /// Update reading mode preference in Firestore
  Future<void> updateReadingMode(String readingMode) async {
    if (_userDoc == null) return;

    try {
      await _userDoc!.update({
        'readingMode': readingMode,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print('✅ Reading mode updated in Firestore: $readingMode');
    } catch (e) {
      print('⚠️ Failed to update reading mode: $e');
    }
  }

  /// Mark tutorial as completed in Firestore
  Future<void> markTutorialCompleted() async {
    if (_userDoc == null) return;

    try {
      await _userDoc!.update({
        'tutorialCompleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print('✅ Tutorial marked completed in Firestore');
    } catch (e) {
      print('⚠️ Failed to mark tutorial completed: $e');
    }
  }
}
