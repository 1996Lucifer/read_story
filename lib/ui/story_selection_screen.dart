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
  bool _isLoading = true;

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
        _isLoading = false;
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
          _isLoading = false;
        });
      }
    } catch (e) {
      print('⚠️ Error initializing StoryService: $e');
      // Fallback to local stories
      if (mounted) {
        setState(() {
          _allStories = StoryLibrary.allStories;
          _isLoading = false;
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
            slivers: [
              // Welcome header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 20),
                  child: AppDesign.buildWelcomeHeader(
                    userName: _userName,
                    greeting: l10n.welcomeBack,
                    nameColor: accentColor,
                  ),
                ),
              ),

              // Continue Reading section (only shown if there are recent stories)
              if (_hasContinueReadingStories) ...[
                SliverToBoxAdapter(
                  child: AppDesign.buildSectionTitle(l10n.continueReading),
                ),

                // Horizontal story cards
                SliverToBoxAdapter(
                  child: _buildFeaturedStories(l10n),
                ),
              ],

              // Beginner stories section
              ..._buildDifficultySection(
                StoryDifficulty.beginner,
                l10n.beginner,
                l10n,
              ),

              // Intermediate stories section
              ..._buildDifficultySection(
                StoryDifficulty.intermediate,
                l10n.intermediate,
                l10n,
              ),

              // Advanced stories section
              ..._buildDifficultySection(
                StoryDifficulty.advanced,
                l10n.advanced,
                l10n,
              ),

              // Bottom padding for nav bar
              SliverToBoxAdapter(
                child: SizedBox(
                    height: 100 + MediaQuery.of(context).viewPadding.bottom),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedStories(AppLocalizations l10n) {
    final stories = _continueStories;
    final accentColor = AppDesign.primaryPurple;

    return SizedBox(
      height: 170,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        itemCount: stories.length,
        itemBuilder: (context, index) {
          final story = stories[index];
          return _buildFeaturedStoryCard(story, accentColor, l10n);
        },
      ),
    );
  }

  Widget _buildFeaturedStoryCard(
      Story story, Color accentColor, AppLocalizations l10n) {
    return GestureDetector(
      onTap: () => _navigateToStory(story),
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.2),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Background gradient
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      accentColor.withValues(alpha: 0.9),
                      accentColor.withValues(alpha: 0.7),
                      const Color(0xFF1A1A2E).withValues(alpha: 0.9),
                    ],
                  ),
                ),
              ),

              // Pattern overlay
              Positioned(
                right: -15,
                top: -15,
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
              ),

              // Content
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Difficulty badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _getDifficultyLabel(story.difficulty, l10n),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Title
                    Text(
                      story.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    _buildStarsRow(
                      _storyStars[story.id],
                      size: 12,
                      earnedColor: const Color(0xFFFFA000),
                      unearnedColor: Colors.white38,
                    ),
                    const SizedBox(height: 6),

                    // Word count and play indicator
                    Row(
                      children: [
                        Icon(
                          Icons.text_fields_rounded,
                          size: 12,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${story.wordCount} ${l10n.words}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 11,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildDifficultySection(
    StoryDifficulty difficulty,
    String title,
    AppLocalizations l10n,
  ) {
    final stories = _storiesByDifficulty(difficulty);
    if (stories.isEmpty) return [];

    return [
      SliverToBoxAdapter(
        child: AppDesign.buildSectionTitle(title),
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 170,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: stories.length,
            itemBuilder: (context, index) {
              return _buildHorizontalStoryCard(stories[index], l10n);
            },
          ),
        ),
      ),
    ];
  }

  Widget _buildHorizontalStoryCard(Story story, AppLocalizations l10n) {
    final accentColor = AppDesign.primaryPurple;

    return GestureDetector(
      onTap: () => _navigateToStory(story),
      child: Container(
        width: 160,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppDesign.border,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Difficulty badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: Color(story.difficultyColor).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: Color(story.difficultyColor),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _getDifficultyLabel(story.difficulty, l10n),
                      style: TextStyle(
                        color: Color(story.difficultyColor),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Title
              Expanded(
                child: Text(
                  story.title,
                  style: const TextStyle(
                    color: AppDesign.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

              // Stars
              _buildStarsRow(_storyStars[story.id], size: 14),
              const SizedBox(height: 8),

              // Bottom row with word count and play button
              Row(
                children: [
                  const Icon(
                    Icons.text_fields_rounded,
                    size: 12,
                    color: AppDesign.textTertiary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${story.wordCount} ${l10n.words}',
                    style: const TextStyle(
                      color: AppDesign.textTertiary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accentColor,
                          accentColor.withValues(alpha: 0.8),
                        ],
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: accentColor.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStarsRow(int? stars,
      {double size = 14, Color? earnedColor, Color? unearnedColor}) {
    final earned = earnedColor ?? const Color(0xFFFFA000);
    final unearned =
        unearnedColor ?? AppDesign.textTertiary.withValues(alpha: 0.5);
    if (stars == null || stars < 1) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(
            3,
            (_) =>
                Icon(Icons.star_outline_rounded, size: size, color: unearned)),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        final isEarned = i < stars;
        return Icon(
          isEarned ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size,
          color: isEarned ? earned : unearned,
        );
      }),
    );
  }

  String _getDifficultyLabel(
      StoryDifficulty difficulty, AppLocalizations l10n) {
    switch (difficulty) {
      case StoryDifficulty.beginner:
        return l10n.beginner;
      case StoryDifficulty.intermediate:
        return l10n.intermediate;
      case StoryDifficulty.advanced:
        return l10n.advanced;
    }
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
