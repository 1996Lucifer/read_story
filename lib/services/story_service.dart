import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/story.dart';

/// Default JSON for [app_version_config] Remote Config key.
/// Structure: root + optional "android" and "ios" overrides.
/// See assets/remote_config/app_version_config.json.
const String _defaultAppVersionConfigJson =
    r'{"min_required_version":"1.0.0","latest_version":"1.0.0","force_update":false,"store_url":"","android":{"min_required_version":"1.0.0","latest_version":"1.0.0","force_update":false,"store_url":""},"ios":{"min_required_version":"1.0.0","latest_version":"1.0.0","force_update":false,"store_url":""}}';

/// Default JSON for [content_sync_config] Remote Config key.
/// See assets/remote_config/content_sync_config.json.
const String _defaultContentSyncConfigJson =
    r'{"show_sync_popup":true,"android":{"show_sync_popup":true},"ios":{"show_sync_popup":true}}';

/// Service to manage stories from Firebase Remote Config
/// Falls back to local stories if Remote Config is unavailable
class StoryService {
  static const String _remoteConfigKey = 'stories';
  static const String _cacheKey = 'cached_stories';
  static const String _cacheTimestampKey = 'cached_stories_timestamp';
  static const Duration _cacheExpiry = Duration(hours: 24);

  final FirebaseRemoteConfig _remoteConfig;
  SharedPreferences? _prefs;

  // Singleton instance and cached stories
  static StoryService? _instance;
  static List<Story>? _cachedStories;
  static bool _isInitialized = false;
  static bool _lastFetchActivated = false;

  StoryService._(this._remoteConfig);

  /// True if the last fetchAndActivate() returned true (new Remote Config was activated).
  /// Used to show "new stories and game words synced" popup. Consume with [consumeLastFetchActivated].
  static bool get lastFetchActivated => _lastFetchActivated;

  /// Returns and clears [lastFetchActivated] so the popup is only shown once per run.
  static bool consumeLastFetchActivated() {
    final v = _lastFetchActivated;
    _lastFetchActivated = false;
    return v;
  }

  /// Check if stories are already loaded
  static bool get isInitialized => _isInitialized;

  /// Get pre-loaded stories (returns empty list if not yet loaded)
  static List<Story> get preloadedStories => _cachedStories ?? [];

  /// Initialize StoryService with Remote Config (singleton)
  static Future<StoryService> initialize() async {
    // Return existing instance if already initialized
    if (_instance != null && _isInitialized) {
      return _instance!;
    }

    final remoteConfig = FirebaseRemoteConfig.instance;

    // Set default values (empty stories - will use local fallback;
    // empty game_words - GameWordsService will use local fallback;
    // app_version_config: JSON for AppVersionService, see assets/remote_config/app_version_config.json)
    await remoteConfig.setDefaults({
      _remoteConfigKey: '[]',
      'game_words': '{}',
      'varna_words': '[]',
      'app_version_config': _defaultAppVersionConfigJson,
      'content_sync_config': _defaultContentSyncConfigJson,
    });

    // Configure fetch settings
    // In debug: allow frequent fetches. In release: throttle to 1 hour.
    await remoteConfig.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 15),
      minimumFetchInterval:
          kDebugMode ? Duration.zero : const Duration(hours: 1),
    ));

    // Try to fetch and activate
    try {
      _lastFetchActivated = await remoteConfig.fetchAndActivate();
    } catch (e) {
      _lastFetchActivated = false;
      print('⚠️ Remote Config fetch failed: $e');
      print('ℹ️ Using local stories and game words. The app works offline.');
      // Defaults ([]) are used; getAllStories/getWordsForLanguage fall back to local
    }

    final service = StoryService._(remoteConfig);
    service._prefs = await SharedPreferences.getInstance();
    _instance = service;
    return service;
  }

  /// Pre-load all stories during splash screen
  static Future<void> preloadStories() async {
    if (_cachedStories != null) return;

    try {
      final service = await initialize();
      _cachedStories = await service.getAllStories();
      _isInitialized = true;
      print('✅ Stories preloaded: ${_cachedStories!.length} stories');
    } catch (e) {
      print('⚠️ Error preloading stories: $e');
      // Fallback to local stories
      _cachedStories = StoryLibrary.allStories;
      _isInitialized = true;
    }
  }

  /// Get all stories (remote + local fallback)
  Future<List<Story>> getAllStories() async {
    print('📖 getAllStories called');
    final remoteStories = await _getRemoteStories();
    print('📖 Remote stories count: ${remoteStories.length}');

    final localStories = StoryLibrary.allStories;
    print('📖 Local stories count: ${localStories.length}');

    // Merge stories, remote stories take precedence (by ID)
    final Map<String, Story> storyMap = {};

    // Add local stories first
    for (final story in localStories) {
      storyMap[story.id] = story;
    }

    // Override with remote stories
    for (final story in remoteStories) {
      storyMap[story.id] = story;
    }

    final result = storyMap.values.toList();
    print('📖 Total merged stories: ${result.length}');
    return result;
  }

  /// Get stories by language
  Future<List<Story>> getStoriesByLanguage(StoryLanguage language) async {
    final allStories = await getAllStories();
    return allStories.where((s) => s.language == language).toList();
  }

  /// Get stories by difficulty
  Future<List<Story>> getStoriesByDifficulty(StoryDifficulty difficulty) async {
    final allStories = await getAllStories();
    return allStories.where((s) => s.difficulty == difficulty).toList();
  }

  /// Get story by ID
  Future<Story?> getStoryById(String id) async {
    final allStories = await getAllStories();
    try {
      return allStories.firstWhere((s) => s.id == id);
    } catch (e) {
      return null;
    }
  }

  /// Fetch stories from Remote Config
  Future<List<Story>> _getRemoteStories() async {
    try {
      // Check cache first
      final cachedStories = await _getCachedStories();
      if (cachedStories != null) {
        return cachedStories;
      }

      // Try to get from Remote Config
      final storiesJson = _remoteConfig.getString(_remoteConfigKey);
      if (storiesJson.isEmpty || storiesJson == '[]') {
        return [];
      }

      final List<dynamic> storiesList = jsonDecode(storiesJson);
      final stories = storiesList
          .map((json) => Story.fromJson(json as Map<String, dynamic>))
          .toList();

      // Cache the stories
      await _cacheStories(stories);

      return stories;
    } catch (e) {
      print('⚠️ Error parsing remote stories: $e');
      // Return cached stories if available
      final cachedStories = await _getCachedStories();
      return cachedStories ?? [];
    }
  }

  /// Get cached stories if not expired
  Future<List<Story>?> _getCachedStories() async {
    if (_prefs == null) return null;

    try {
      final timestamp = _prefs!.getInt(_cacheTimestampKey);
      if (timestamp == null) return null;

      final cacheTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
      final now = DateTime.now();

      if (now.difference(cacheTime) > _cacheExpiry) {
        // Cache expired
        return null;
      }

      final cachedJson = _prefs!.getString(_cacheKey);
      if (cachedJson == null) return null;

      final List<dynamic> storiesList = jsonDecode(cachedJson);
      return storiesList
          .map((json) => Story.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      print('⚠️ Error reading cached stories: $e');
      return null;
    }
  }

  /// Cache stories locally
  Future<void> _cacheStories(List<Story> stories) async {
    if (_prefs == null) return;

    try {
      final storiesJson = jsonEncode(
        stories.map((s) => s.toJson()).toList(),
      );
      await _prefs!.setString(_cacheKey, storiesJson);
      await _prefs!.setInt(
        _cacheTimestampKey,
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (e) {
      print('⚠️ Error caching stories: $e');
    }
  }

  /// Force refresh stories from Remote Config
  Future<void> refreshStories() async {
    try {
      await _remoteConfig.fetchAndActivate();
      // Clear cache to force reload
      if (_prefs != null) {
        await _prefs!.remove(_cacheKey);
        await _prefs!.remove(_cacheTimestampKey);
      }
    } catch (e) {
      print('⚠️ Error refreshing stories: $e');
    }
  }
}
