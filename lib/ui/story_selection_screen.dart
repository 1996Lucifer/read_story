import 'package:flutter/material.dart';
import 'package:read_story/widgets/corner_blob.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../models/story.dart';
import '../services/auth_service.dart';
import '../services/language_service.dart';
import '../services/preferences_service.dart';
import '../services/story_service.dart';
import '../services/user_stats_service.dart';
import '../widgets/story_card.dart';
import 'read_along_screen.dart';

/// Beautiful story selection screen that shows stories based on selected language
class StorySelectionScreen extends StatefulWidget {
  const StorySelectionScreen({super.key});

  @override
  State<StorySelectionScreen> createState() => _StorySelectionScreenState();
}

class _StorySelectionScreenState extends State<StorySelectionScreen> {
  final LanguageService _languageService = LanguageService();
  final AuthService _authService = AuthService();
  final UserStatsService _userStatsService = UserStatsService();
  StoryLanguage _selectedLanguage = StoryLanguage.hindi;
  List<Story> _allStories = [];
  List<Story> _continueReadingStories = [];
  Map<String, int> _storyStars = {};

  @override
  void initState() {
    super.initState();
    _loadStories();
    _loadLanguage();
    _loadContinueReadingStories();
    _loadStoryStars();
    _languageService.addListener(_onLanguageChanged);
  }

  Future<void> _loadStoryStars() async {
    final map = await _userStatsService.getStoryStarsMap();
    if (mounted) setState(() => _storyStars = map);
  }

  void _loadStories() {
    print('🎨 _loadStories called. Initialized: ${StoryService.isInitialized}');
    // Use pre-loaded stories from splash screen (no async needed)
    if (StoryService.isInitialized) {
      setState(() {
        _allStories = StoryService.preloadedStories;
      });
    } else {
      // Fallback: load stories if not pre-loaded (shouldn't happen normally)
      _initializeStoryService();
    }
  }

  Future<void> _initializeStoryService() async {
    try {
      final service = await StoryService.initialize();
      final stories = await service.getAllStories();
      if (mounted) {
        setState(() {
          _allStories = stories;
        });
      }
    } catch (e) {
      print('⚠️ Error initializing StoryService: $e');
      // Fallback to local stories
      if (mounted) {
        setState(() {
          _allStories = StoryLibrary.allStories;
        });
      }
    }
  }

  Future<void> _loadLanguage() async {
    final locale = await _languageService.loadSavedLanguage();
    setState(() {
      _selectedLanguage = _mapLocaleToStoryLanguage(locale.languageCode);
    });
  }

  Future<void> _loadContinueReadingStories() async {
    final recentStories = await _userStatsService.getRecentStories();
    print(
        '🎨 Recent stories loaded from stats service: ${recentStories.length}');

    // Get last 5 recently read stories (both completed and incomplete)
    final recentStoryIds =
        recentStories.take(5).map((s) => s['storyId'] as String).toList();

    if (recentStoryIds.isEmpty) return;

    // Wait for stories to be loaded
    if (_allStories.isEmpty && StoryService.isInitialized) {
      _allStories = StoryService.preloadedStories;
    }

    // Map story IDs to actual Story objects
    final continueStories = <Story>[];
    for (final storyId in recentStoryIds) {
      final story = _allStories.where((s) => s.id == storyId).firstOrNull;
      if (story != null) {
        continueStories.add(story);
      }
    }

    if (mounted) {
      setState(() {
        _continueReadingStories = continueStories;
      });
    }
  }

  void _onLanguageChanged() {
    final locale = _languageService.currentLocale;
    if (locale != null) {
      setState(() {
        _selectedLanguage = _mapLocaleToStoryLanguage(locale.languageCode);
      });
    }
  }

  StoryLanguage _mapLocaleToStoryLanguage(String languageCode) {
    return languageCode == 'sa' ? StoryLanguage.sanskrit : StoryLanguage.hindi;
  }

  List<Story> get _storiesForLanguage {
    return _allStories.where((s) => s.language == _selectedLanguage).toList();
  }

  List<Story> _storiesByDifficulty(StoryDifficulty difficulty) {
    return _storiesForLanguage
        .where((s) => s.difficulty == difficulty)
        .toList();
  }

  List<Story> get _continueStories => _continueReadingStories;
  bool get _hasContinueReadingStories => _continueReadingStories.isNotEmpty;

  // Cache sorted/filtered lists to avoid re-computing in build
  Map<StoryDifficulty, List<Story>> _cachedStoriesByDifficulty = {};

  @override
  void didUpdateWidget(StorySelectionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateCachedStories();
  }

  void _updateCachedStories() {
    _cachedStoriesByDifficulty = {
      StoryDifficulty.beginner: _storiesByDifficulty(StoryDifficulty.beginner),
      StoryDifficulty.intermediate: _storiesByDifficulty(StoryDifficulty.intermediate),
      StoryDifficulty.advanced: _storiesByDifficulty(StoryDifficulty.advanced),
    };
  }

  String get _userName {
    return _authService.displayName ?? 'Reader';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accentColor = AppDesign.primaryPurple;

    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
        child: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            cacheExtent: 2000, // Preload content generously
            slivers: [
              SliverList(
                delegate: SliverChildListDelegate([
                  // Welcome header
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: AppDesign.buildWelcomeHeader(
                      userName: _userName,
                      greeting: l10n.welcomeBack,
                      nameColor: accentColor,
                    ),
                  ),

                  // Continue Reading section
                  if (_hasContinueReadingStories) ...[
                    AppDesign.buildSectionTitle(l10n.continueReading),
                    _buildFeaturedStories(l10n),
                  ],

                  // Beginner stories section
                  ..._buildDifficultySection2(
                    StoryDifficulty.beginner,
                    l10n.beginner,
                    l10n,
                  ),

                  // Intermediate stories section
                  ..._buildDifficultySection2(
                    StoryDifficulty.intermediate,
                    l10n.intermediate,
                    l10n,
                  ),

                  // Advanced stories section
                  ..._buildDifficultySection2(
                    StoryDifficulty.advanced,
                    l10n.advanced,
                    l10n,
                  ),

                  // Bottom padding for nav bar
                  SizedBox(
                      height: 100 + MediaQuery.of(context).viewPadding.bottom),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedStories(AppLocalizations l10n) {
    final stories = _continueStories;

    return SizedBox(
      height: 170,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: stories.length,
        itemExtent: 176, // 160 width + 16 margin
        itemBuilder: (context, index) {
          final story = stories[index];
          return FeaturedStoryCard(
            story: story,
            onTap: () => _navigateToStory(story),
            starCount: _storyStars[story.id],
          );
        },
      ),
    );
  }

  List<Widget> _buildDifficultySection2(
    StoryDifficulty difficulty,
    String title,
    AppLocalizations l10n,
  ) {
    // Use cached list if available to avoid filtering on every build
    final stories = _cachedStoriesByDifficulty[difficulty] ?? _storiesByDifficulty(difficulty);
    if (stories.isEmpty) return [];

    return [
      AppDesign.buildSectionTitle(title),
      SizedBox(
        height: 170,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          itemCount: stories.length,
          itemExtent: 176, // 160 width + 16 margin
          itemBuilder: (context, index) {
            final story = stories[index];
            return HorizontalStoryCard(
              story: story,
              onTap: () => _navigateToStory(story),
              starCount: _storyStars[story.id],
            );
          },
        ),
      ),
    ];
  }



  Future<void> _navigateToStory(Story story) async {
    final prefs = PreferencesService();
    final readingMode = await prefs.getReadingMode();

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ReadAlongScreen(story: story, readingMode: readingMode),
      ),
    );
    // Refresh stars when returning (user may have completed the story)
    if (mounted) _loadStoryStars();
  }

  @override
  void dispose() {
    _languageService.removeListener(_onLanguageChanged);
    super.dispose();
  }
}
