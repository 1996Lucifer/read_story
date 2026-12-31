import 'package:flutter/material.dart';
import 'package:read_story/services/word_sound_scorer.dart';

/// Optimized word grid that only rebuilds when scores/current word changes
class WordGrid extends StatefulWidget {
  final List<String> displayItems; // Includes words and punctuation
  final List<int?> displayToWordIndex; // Maps display index to word index (null for punctuation)
  final Map<int, double> scores;
  final Map<int, int> attempts; // Track attempts per word
  final int currentWordIndex;
  final bool isListening;
  final Future<void> Function() onStopListening;
  final Future<void> Function(String) onSpeakWord;

  const WordGrid({
    super.key,
    required this.displayItems,
    required this.displayToWordIndex,
    required this.scores,
    required this.attempts,
    required this.currentWordIndex,
    required this.isListening,
    required this.onStopListening,
    required this.onSpeakWord,
  });

  @override
  State<WordGrid> createState() => _WordGridState();
}

class _WordGridState extends State<WordGrid> with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Color _textColor(int? wordIndex) {
    if (wordIndex == null) {
      // Punctuation - show in gray
      return const Color(0xFF64748B);
    }

    final s = widget.scores[wordIndex] ?? 0.0;
    final attemptCount = widget.attempts[wordIndex] ?? 0;
    final isCurrent = wordIndex == widget.currentWordIndex;
    final isPast = wordIndex < widget.currentWordIndex;

    // Completed words - green, or lime when it was close (offered for practice)
    if (s >= WordSoundScorer.passMark) {
      if (s < WordSoundScorer.correctMark) return const Color(0xFF84CC16);
      return const Color(0xFF10B981); // Green for completed
    }

    // Past words that were attempted but not fully recognized
    if (isPast) {
      // Failed words after max attempts (low score + 3 attempts) - red for practice
      if (s <= 0.35 && attemptCount >= 3) {
        return const Color(0xFFEF4444); // Red - failed after 3 attempts
      }
      // Partial match - orange for practice
      if (s > 0.35 && s < 0.7) {
        return const Color(0xFFF97316); // Orange - could improve
      }
      // Low score but not enough attempts - treat as not attempted (dark)
      return const Color(0xFF1E293B);
    }

    // For current word only, show progress colors
    if (isCurrent) {
      if (s >= 0.5) {
        return const Color(0xFFF97316); // Orange for partial match
      } else if (s > 0.0) {
        return const Color(0xFFEF4444); // Red for struggling
      } else {
        return const Color(0xFF8B5CF6); // Purple - ready to read
      }
    }

    // Future words (not yet attempted)
    return const Color(0xFF1E293B); // Dark slate for unread/waiting
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.start,
        children: List.generate(widget.displayItems.length, (displayIndex) {
          final wordIndex = widget.displayToWordIndex[displayIndex];
          final isPunctuation = wordIndex == null;
          final isCurrent = wordIndex == widget.currentWordIndex;

          Widget wordWidget = GestureDetector(
            onTap: isPunctuation
                ? null // Don't allow tapping punctuation
                : () async {
                    // Use the callback which handles stop/speak/resume lifecycle
                    await widget.onSpeakWord(widget.displayItems[displayIndex]);
                  },
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 350),
              style: TextStyle(
                fontSize: 28,
                height: 1.5,
                color: _textColor(wordIndex),
                fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                decoration:
                    isCurrent ? TextDecoration.underline : TextDecoration.none,
                decorationColor: const Color(0xFFF97316),
                decorationThickness: 2,
              ),
              child: Text(widget.displayItems[displayIndex]),
            ),
          );

          // Add pulse animation to current word
          if (isCurrent && !isPunctuation) {
            return AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: _pulseAnimation.value,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF8B5CF6).withValues(alpha: 0.3),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: child,
                  ),
                );
              },
              child: wordWidget,
            );
          }

          return wordWidget;
        }),
      ),
    );
  }
}
