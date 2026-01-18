import 'package:flutter/material.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../models/story.dart';
import '../services/language_service.dart';
import '../services/preferences_service.dart';
import 'read_along_screen.dart';

/// Beautiful story selection screen that shows stories based on selected language
class StorySelectionScreen extends StatefulWidget {
  const StorySelectionScreen({super.key});

  @override
  State<StorySelectionScreen> createState() => _StorySelectionScreenState();
}

class _StorySelectionScreenState extends State<StorySelectionScreen> {
  final LanguageService _languageService = LanguageService();
  StoryLanguage _selectedLanguage = StoryLanguage.hindi;
  StoryDifficulty? _selectedDifficulty;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
    _languageService.addListener(_onLanguageChanged);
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
    var stories = StoryLibrary.getStoriesByLanguage(_selectedLanguage);
    if (_selectedDifficulty != null) {
      stories =
          stories.where((s) => s.difficulty == _selectedDifficulty).toList();
    }
    return stories;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppDesign.backgroundGradient,
        ),
        child: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              _buildDifficultyFilter(l10n),
              Expanded(child: _buildStoryGrid(l10n)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final accentColor = _selectedLanguage == StoryLanguage.sanskrit
        ? AppDesign.primaryPurple
        : AppDesign.primaryGreen;

    return AppDesign.buildModernHeader(
      title: 'Read Story',
      subtitle: _selectedLanguage == StoryLanguage.sanskrit
          ? 'संस्कृत पठनम्'
          : 'हिंदी पढ़ें',
      accentColor: accentColor,
    );
  }

  Widget _buildDifficultyFilter(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _buildFilterChip(null, l10n.all),
            const SizedBox(width: 8),
            _buildFilterChip(StoryDifficulty.beginner, l10n.beginner),
            const SizedBox(width: 8),
            _buildFilterChip(StoryDifficulty.intermediate, l10n.intermediate),
            const SizedBox(width: 8),
            _buildFilterChip(StoryDifficulty.advanced, l10n.advanced),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(StoryDifficulty? difficulty, String label) {
    final isSelected = _selectedDifficulty == difficulty;
    final accentColor = _selectedLanguage == StoryLanguage.sanskrit
        ? AppDesign.primaryPurple
        : AppDesign.primaryGreen;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Transform.scale(
          scale: 0.8 + (value * 0.2),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: AppDesign.buildFilterChip(
        label: label,
        isSelected: isSelected,
        onTap: () => setState(() => _selectedDifficulty = difficulty),
        accentColor: accentColor,
        icon: Icons.check_circle_rounded,
      ),
    );
  }

  Widget _buildStoryGrid(AppLocalizations l10n) {
    final stories = _filteredStories;
    final accentColor = _selectedLanguage == StoryLanguage.sanskrit
        ? AppDesign.primaryPurple
        : AppDesign.primaryGreen;

    if (stories.isEmpty) {
      return Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOut,
          builder: (context, value, child) {
            return Transform.scale(
              scale: 0.8 + (value * 0.2),
              child: Opacity(
                opacity: value,
                child: child,
              ),
            );
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      accentColor.withValues(alpha: 0.1),
                      accentColor.withValues(alpha: 0.05),
                    ],
                  ),
                ),
                child: Icon(
                  Icons.auto_stories_outlined,
                  size: 64,
                  color: accentColor.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'No stories found',
                style: TextStyle(
                  color: Color(0xFF475569),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Try changing the difficulty filter',
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 0.75,
        crossAxisSpacing: 20,
        mainAxisSpacing: 20,
      ),
      itemCount: stories.length,
      itemBuilder: (context, index) {
        return _buildStoryCard(stories[index], index, l10n);
      },
    );
  }

  Widget _buildStoryCard(Story story, int index, AppLocalizations l10n) {
    final accentColor = _selectedLanguage == StoryLanguage.sanskrit
        ? AppDesign.primaryPurple
        : AppDesign.primaryGreen;

    // Get localized difficulty label
    String getDifficultyLabel(StoryDifficulty difficulty) {
      switch (difficulty) {
        case StoryDifficulty.beginner:
          return l10n.beginner;
        case StoryDifficulty.intermediate:
          return l10n.intermediate;
        case StoryDifficulty.advanced:
          return l10n.advanced;
      }
    }

    // Staggered animation
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 400 + (index * 100)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 50 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.white,
              Color(0xFFFAFAFA),
            ],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.15),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: -4,
            ),
            BoxShadow(
              color: accentColor.withValues(alpha: 0.12),
              blurRadius: 40,
              offset: const Offset(0, 16),
              spreadRadius: -8,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(28),
            splashColor: accentColor.withValues(alpha: 0.15),
            highlightColor: accentColor.withValues(alpha: 0.08),
            onTap: () => _navigateToStory(story),
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Difficulty badge with modern design
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(story.difficultyColor).withValues(alpha: 0.2),
                              Color(story.difficultyColor).withValues(alpha: 0.15),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Color(story.difficultyColor)
                                .withValues(alpha: 0.4),
                            width: 1.5,
                          ),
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
                              getDifficultyLabel(story.difficulty),
                              style: TextStyle(
                                color: Color(story.difficultyColor),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Title with better typography
                  Text(
                    story.title,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      letterSpacing: -0.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const Spacer(),

                  // Divider
                  Container(
                    height: 1,
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accentColor.withValues(alpha: 0.0),
                          accentColor.withValues(alpha: 0.2),
                          accentColor.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
                  ),

                  // Word count with modern play button
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.text_fields_rounded,
                                size: 14,
                                color: Color(0xFF64748B),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${story.wordCount} ${l10n.words}',
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              accentColor,
                              accentColor.withValues(alpha: 0.8),
                            ],
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: accentColor.withValues(alpha: 0.4),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: Colors.white,
                          size: 20,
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

  Future<void> _navigateToStory(Story story) async {
    // Get reading mode from preferences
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
