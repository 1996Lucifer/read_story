import 'package:flutter/material.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../models/story.dart';
import '../services/auth_service.dart';
import '../services/language_service.dart';
import '../services/preferences_service.dart';
import '../services/story_service.dart';
import '../widgets/corner_blob.dart';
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
  StoryLanguage _selectedLanguage = StoryLanguage.hindi;
  StoryDifficulty? _selectedDifficulty;
  List<Story> _allStories = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadStories();
    _loadLanguage();
    _languageService.addListener(_onLanguageChanged);
  }

  void _loadStories() {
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

  List<Story> get _filteredStories {
    var stories =
        _allStories.where((s) => s.language == _selectedLanguage).toList();
    if (_selectedDifficulty != null) {
      stories =
          stories.where((s) => s.difficulty == _selectedDifficulty).toList();
    }
    return stories;
  }

  List<Story> get _featuredStories {
    // Get first 3-4 stories as featured for horizontal scroll
    return _allStories
        .where((s) => s.language == _selectedLanguage)
        .take(4)
        .toList();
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
            slivers: [
              // Welcome header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: AppDesign.buildWelcomeHeader(
                    userName: _userName,
                    greeting: l10n.welcomeBack,
                    nameColor: accentColor,
                  ),
                ),
              ),

              // Today's Stories section
              SliverToBoxAdapter(
                child: AppDesign.buildSectionTitle(l10n.todaysStories),
              ),

              // Horizontal story cards
              SliverToBoxAdapter(
                child: _isLoading
                    ? const SizedBox(
                        height: 230,
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _buildFeaturedStories(l10n),
              ),

              // All Stories section with filter
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.allStories,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppDesign.textPrimary,
                        ),
                      ),
                      _buildFilterDropdown(l10n, accentColor),
                    ],
                  ),
                ),
              ),

              // Story grid
              _buildStoryGrid(l10n),

              // Bottom padding for nav bar
              const SliverToBoxAdapter(
                child: SizedBox(height: 100),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeaturedStories(AppLocalizations l10n) {
    final stories = _featuredStories;
    final accentColor = AppDesign.primaryPurple;

    return SizedBox(
      height: 230,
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
        width: 165,
        height: 220,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: accentColor.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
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
                right: -20,
                top: -20,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
              ),

              // Content
              Padding(
                padding: const EdgeInsets.all(16),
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
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Word count and play indicator
                    Row(
                      children: [
                        Icon(
                          Icons.text_fields_rounded,
                          size: 14,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${story.wordCount} ${l10n.words}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 12,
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
                            size: 16,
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

  Widget _buildFilterDropdown(AppLocalizations l10n, Color accentColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.3),
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<StoryDifficulty?>(
          value: _selectedDifficulty,
          icon: Icon(Icons.keyboard_arrow_down, color: accentColor, size: 20),
          isDense: true,
          style: TextStyle(
            color: accentColor,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          dropdownColor: AppDesign.bgWhite,
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(l10n.all),
            ),
            DropdownMenuItem(
              value: StoryDifficulty.beginner,
              child: Text(l10n.beginner),
            ),
            DropdownMenuItem(
              value: StoryDifficulty.intermediate,
              child: Text(l10n.intermediate),
            ),
            DropdownMenuItem(
              value: StoryDifficulty.advanced,
              child: Text(l10n.advanced),
            ),
          ],
          onChanged: (value) {
            setState(() => _selectedDifficulty = value);
          },
        ),
      ),
    );
  }

  Widget _buildStoryGrid(AppLocalizations l10n) {
    if (_isLoading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final stories = _filteredStories;
    final accentColor = AppDesign.primaryPurple;

    if (stories.isEmpty) {
      return SliverToBoxAdapter(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accentColor.withValues(alpha: 0.1),
              ),
              child: Icon(
                Icons.auto_stories_outlined,
                size: 48,
                color: accentColor.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No stories found',
              style: TextStyle(
                color: AppDesign.textSecondary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.78,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) => _buildStoryCard(stories[index], index, l10n),
          childCount: stories.length,
        ),
      ),
    );
  }

  Widget _buildStoryCard(Story story, int index, AppLocalizations l10n) {
    final accentColor = AppDesign.primaryPurple;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + (index * 80)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 30 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: Container(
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
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            splashColor: accentColor.withValues(alpha: 0.1),
            onTap: () => _navigateToStory(story),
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
                      color:
                          Color(story.difficultyColor).withValues(alpha: 0.15),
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
                  const SizedBox(height: 12),

                  // Title
                  Expanded(
                    child: Text(
                      story.title,
                      style: const TextStyle(
                        color: AppDesign.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Bottom row with word count and play button
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppDesign.bgGray,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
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
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.all(8),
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
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ReadAlongScreen(story: story, readingMode: readingMode),
      ),
    );
  }

  @override
  void dispose() {
    _languageService.removeListener(_onLanguageChanged);
    super.dispose();
  }
}
