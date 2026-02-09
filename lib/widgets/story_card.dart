import 'package:flutter/material.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../models/story.dart';

class FeaturedStoryCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  final int? starCount;

  const FeaturedStoryCard({
    super.key,
    required this.story,
    required this.onTap,
    this.starCount,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accentColor = AppDesign.primaryPurple;

    return GestureDetector(
      onTap: onTap,
      child: RepaintBoundary(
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
                      StoryStarsRow(
                        stars: starCount,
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
}

class HorizontalStoryCard extends StatelessWidget {
  final Story story;
  final VoidCallback onTap;
  final int? starCount;

  const HorizontalStoryCard({
    super.key,
    required this.story,
    required this.onTap,
    this.starCount,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accentColor = AppDesign.primaryPurple;

    return GestureDetector(
      onTap: onTap,
      child: RepaintBoundary(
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
                StoryStarsRow(stars: starCount, size: 14),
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
}

class StoryStarsRow extends StatelessWidget {
  final int? stars;
  final double size;
  final Color? earnedColor;
  final Color? unearnedColor;

  const StoryStarsRow({
    super.key,
    this.stars,
    this.size = 14,
    this.earnedColor,
    this.unearnedColor,
  });

  @override
  Widget build(BuildContext context) {
    final earned = earnedColor ?? const Color(0xFFFFA000);
    final unearned =
        unearnedColor ?? AppDesign.textTertiary.withValues(alpha: 0.5);

    if (stars == null || stars! < 1) {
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
        final isEarned = i < stars!;
        return Icon(
          isEarned ? Icons.star_rounded : Icons.star_outline_rounded,
          size: size,
          color: isEarned ? earned : unearned,
        );
      }),
    );
  }
}
