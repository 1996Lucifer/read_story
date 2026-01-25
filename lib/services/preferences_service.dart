import 'package:shared_preferences/shared_preferences.dart';
import '../models/reading_mode.dart';

/// Service to manage app preferences and persistent storage
/// This service handles local storage only - sync is handled by UserStatsService
class PreferencesService {
  static const String _keyTutorialCompleted = 'tutorial_completed';
  static const String _keyReadingMode = 'reading_mode';
  static const String _keyTotalWordsRead = 'total_words_read';
  static const String _keyTotalStoriesCompleted = 'total_stories_completed';
  static const String _keyStreakDays = 'streak_days';
  static const String _keyLastReadDate = 'last_read_date';
  static const String _keyShowSyncPopup = 'show_sync_popup';

  // Singleton pattern
  static final PreferencesService _instance = PreferencesService._internal();
  factory PreferencesService() => _instance;
  PreferencesService._internal();

  SharedPreferences? _prefs;

  /// Initialize SharedPreferences
  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Check if tutorial has been completed
  Future<bool> isTutorialCompleted() async {
    await init();
    return _prefs?.getBool(_keyTutorialCompleted) ?? false;
  }

  /// Mark tutorial as completed
  Future<void> markTutorialCompleted() async {
    await init();
    await _prefs?.setBool(_keyTutorialCompleted, true);
  }

  /// Reset tutorial (for testing purposes)
  Future<void> resetTutorial() async {
    await init();
    await _prefs?.remove(_keyTutorialCompleted);
  }

  // ================= STORY SYNC POPUP =================

  /// Whether to show the "new stories and game words synced" popup. Default true.
  Future<bool> getShowSyncPopup() async {
    await init();
    return _prefs?.getBool(_keyShowSyncPopup) ?? true;
  }

  Future<void> setShowSyncPopup(bool value) async {
    await init();
    await _prefs?.setBool(_keyShowSyncPopup, value);
  }

  // ================= READING MODE =================

  /// Get the current reading mode
  Future<ReadingMode> getReadingMode() async {
    await init();
    final modeString = _prefs?.getString(_keyReadingMode);
    if (modeString == 'word') {
      return ReadingMode.word;
    } else if (modeString == 'fluent') {
      return ReadingMode.fluent;
    }
    return ReadingMode.sentence; // Default to sentence mode
  }

  /// Set the reading mode
  Future<void> setReadingMode(ReadingMode mode) async {
    await init();
    await _prefs?.setString(_keyReadingMode, mode.name);
  }

  // ================= REWARDS & STATS =================

  /// Get total words read
  Future<int> getTotalWordsRead() async {
    await init();
    return _prefs?.getInt(_keyTotalWordsRead) ?? 0;
  }

  /// Increment total words read
  Future<void> incrementWordsRead(int count) async {
    await init();
    final current = await getTotalWordsRead();
    await _prefs?.setInt(_keyTotalWordsRead, current + count);
  }

  /// Get total stories completed
  Future<int> getTotalStoriesCompleted() async {
    await init();
    return _prefs?.getInt(_keyTotalStoriesCompleted) ?? 0;
  }

  /// Increment total stories completed
  Future<void> incrementStoriesCompleted() async {
    await init();
    final current = await getTotalStoriesCompleted();
    await _prefs?.setInt(_keyTotalStoriesCompleted, current + 1);

    // Update streak
    await _updateStreak();
  }

  /// Get current streak days
  Future<int> getStreakDays() async {
    await init();
    return _prefs?.getInt(_keyStreakDays) ?? 0;
  }

  /// Update streak based on last read date
  Future<void> _updateStreak() async {
    await init();
    final lastReadString = _prefs?.getString(_keyLastReadDate);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (lastReadString == null) {
      // First time reading
      await _prefs?.setInt(_keyStreakDays, 1);
      await _prefs?.setString(_keyLastReadDate, today.toIso8601String());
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
      final currentStreak = await getStreakDays();
      await _prefs?.setInt(_keyStreakDays, currentStreak + 1);
      await _prefs?.setString(_keyLastReadDate, today.toIso8601String());
    } else {
      // Streak broken, reset to 1
      await _prefs?.setInt(_keyStreakDays, 1);
      await _prefs?.setString(_keyLastReadDate, today.toIso8601String());
    }
  }
}
