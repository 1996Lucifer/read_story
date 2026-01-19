import 'dart:convert';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/story.dart';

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

  StoryService._(this._remoteConfig);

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

    // Set default values (empty stories - will use local fallback)
    await remoteConfig.setDefaults({
      _remoteConfigKey: '[]',
    });

    // Configure fetch settings
    await remoteConfig.setConfigSettings(RemoteConfigSettings(
      fetchTimeout: const Duration(seconds: 10),
      minimumFetchInterval: const Duration(hours: 1),
    ));

    // Try to fetch and activate
    try {
      await remoteConfig.fetchAndActivate();
    } catch (e) {
      print('⚠️ Failed to fetch Remote Config: $e');
      // Continue with cached/default values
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
    final remoteStories = await _getRemoteStories();
    final localStories = StoryLibrary.allStories;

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

    return storyMap.values.toList();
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
