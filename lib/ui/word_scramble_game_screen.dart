import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../services/game_words_service.dart';
import '../services/language_service.dart';
import '../services/tts_service.dart';
import '../tutor_state.dart';
import '../widgets/corner_blob.dart';
import '../widgets/reading_tutor.dart';

/// Splits [word] into graphemes (user‑perceived characters) for any script.
List<String> _graphemes(String word) {
  return word.characters.toList();
}

/// Shuffles a new list and returns it.
List<String> _shuffle(List<String> list, Random rng) {
  final out = List<String>.from(list);
  out.shuffle(rng);
  return out;
}

/// TTS locale for app language code.
String _ttsLangForCode(String code) {
  switch (code) {
    case 'en':
      return 'en-IN';
    case 'hi':
      return 'hi-IN';
    case 'sa':
      return 'hi-IN';
    default:
      return 'en-IN';
  }
}

class WordScrambleGameScreen extends StatefulWidget {
  const WordScrambleGameScreen({super.key});

  @override
  State<WordScrambleGameScreen> createState() => _WordScrambleGameScreenState();
}

class _WordScrambleGameScreenState extends State<WordScrambleGameScreen> {
  final Random _rng = Random();
  final LanguageService _languageService = LanguageService();
  final TtsService _ttsService = TtsService();
  final GameWordsService _gameWordsService = GameWordsService();

  List<String> _wordPool = [];
  String _currentWord = '';
  List<String?> _filledBlanks = [];
  List<String> _letterPool = [];
  int _score = 0;
  bool _showSuccess = false;
  bool _showWrong = false;
  String _lastLanguageCode = 'en';
  bool _isLoading = true;

  TutorState _tutorState = TutorState.idle;
  String? _tutorSpokenText;

  String get _languageCode =>
      _languageService.currentLocale?.languageCode ?? 'en';

  @override
  void initState() {
    super.initState();
    _lastLanguageCode = _languageCode;
    _loadGame();
  }

  @override
  void dispose() {
    _ttsService.stop();
    super.dispose();
  }

  Future<void> _loadGame() async {
    await _initPool();
    if (!mounted) return;
    setState(() => _isLoading = false);
    _nextWord();
  }

  Future<void> _initPool() async {
    final list = await _gameWordsService.getWordsForLanguage(_languageCode);
    if (!mounted) return;
    setState(() {
      _wordPool = list..shuffle(_rng);
    });
  }

  Future<void> _speakWord(String text) async {
    if (text.isEmpty) return;
    if (!mounted) return;
    setState(() {
      _tutorState = TutorState.listening;
      _tutorSpokenText = text;
    });
    try {
      await _ttsService.setLanguage(_ttsLangForCode(_languageCode));
      await _ttsService.speak(text);
    } finally {
      if (mounted) {
        setState(() {
          _tutorState = TutorState.idle;
          _tutorSpokenText = null;
        });
      }
    }
  }

  void _nextWord() async {
    await _ttsService.stop();
    if (_wordPool.isEmpty) await _initPool();
    if (!mounted || _wordPool.isEmpty) return;
    final word = _wordPool.removeAt(0);
    final chars = _graphemes(word);
    if (chars.length < 2) {
      _nextWord();
      return;
    }
    setState(() {
      _currentWord = word;
      _filledBlanks = List.filled(chars.length, null);
      _letterPool = _shuffle(chars, _rng);
      _showSuccess = false;
      _showWrong = false;
    });
    // Tutor speaks only when user taps; no auto-speak on new word
  }

  void _onLetterTapped(String letter, int poolIndex) {
    final i = _filledBlanks.indexWhere((c) => c == null);
    if (i < 0) return;
    HapticFeedback.lightImpact();
    setState(() {
      _letterPool.removeAt(poolIndex);
      _filledBlanks[i] = letter;
    });
    if (_filledBlanks.every((c) => c != null)) {
      _check();
    }
  }

  void _onBlankTapped(int index) {
    final c = _filledBlanks[index];
    if (c == null) return;
    setState(() {
      _filledBlanks[index] = null;
      _letterPool.add(c);
    });
  }

  void _check() {
    if (_filledBlanks.any((c) => c == null)) return;
    final answer = _filledBlanks.map((c) => c!).join();
    if (answer == _currentWord) {
      HapticFeedback.mediumImpact();
      setState(() {
        _score += 1;
        _showSuccess = true;
        _showWrong = false;
      });
      // Auto-move to next word after a short delay (no tap needed)
      Future.delayed(const Duration(milliseconds: 1000), () {
        if (mounted) _nextWord();
      });
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _showWrong = true;
        _showSuccess = false;
      });
      // Tutor speaks only when user taps
    }
  }

  void _clear() {
    setState(() {
      for (var i = 0; i < _filledBlanks.length; i++) {
        final c = _filledBlanks[i];
        if (c != null) _letterPool.add(c);
        _filledBlanks[i] = null;
      }
      _showSuccess = false;
      _showWrong = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final locale = _languageService.currentLocale ?? const Locale('en');
    final langCode = locale.languageCode;

    // Refresh word pool if language changed (e.g. from settings)
    if (_lastLanguageCode != langCode) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        _lastLanguageCode = langCode;
        await _initPool();
        if (mounted) _nextWord();
      });
    }

    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: ScreenBackground(
          color: AppDesign.primaryPurple,
          child: Center(
            child: CircularProgressIndicator(color: AppDesign.primaryPurple),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
        child: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(Icons.arrow_back_rounded),
                                color: AppDesign.textPrimary,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                l10n?.gameWordScramble ?? 'Word Scramble',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: AppDesign.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppDesign.primaryPurple
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: AppDesign.primaryPurple
                                    .withValues(alpha: 0.3),
                              ),
                            ),
                            child: Text(
                              '${l10n?.gameScore ?? 'Score'}: $_score',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppDesign.primaryPurple,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      l10n?.gameFillBlanks ?? 'Tap letters to fill the blanks',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppDesign.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Tutor: speaks the word only when tapped (tap to hear)
                    Transform.scale(
                      scale: 0.88,
                      child: ReadingTutor(
                        state: _tutorState,
                        message: _tutorSpokenText,
                        onTap: () => _speakWord(_currentWord),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Blanks
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        runSpacing: 8,
                        spacing: 8,
                        children: List.generate(_filledBlanks.length, (i) {
                          final c = _filledBlanks[i];
                          return _BlankTile(
                            character: c,
                            onTap: () => _onBlankTapped(i),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 32),
                    // Letter pool
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        runSpacing: 10,
                        spacing: 10,
                        children: List.generate(_letterPool.length, (i) {
                          return _LetterChip(
                            letter: _letterPool[i],
                            onTap: () => _onLetterTapped(_letterPool[i], i),
                          );
                        }),
                      ),
                    ),
                    const Spacer(),
                    // Feedback
                    if (_showSuccess)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle,
                                color: AppDesign.primaryGreen, size: 28),
                            const SizedBox(width: 8),
                            Text(
                              l10n?.gameCorrect ?? 'Correct!',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppDesign.primaryGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_showWrong)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.cancel,
                                color: AppDesign.accentRed, size: 28),
                            const SizedBox(width: 8),
                            Text(
                              l10n?.gameWrong ?? 'Try again',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppDesign.accentRed,
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Buttons (Clear and Next; Check runs automatically when all blanks are filled)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: _GameButton(
                              label: l10n?.gameClear ?? 'Clear',
                              icon: Icons.refresh_rounded,
                              onPressed: _clear,
                              color: AppDesign.textSecondary,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: _GameButton(
                              label: l10n?.gameNext ?? 'Next',
                              icon: Icons.skip_next_rounded,
                              onPressed: _nextWord,
                              color: AppDesign.primaryGreen,
                            ),
                          ),
                        ],
                      ),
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
}

class _BlankTile extends StatelessWidget {
  final String? character;
  final VoidCallback onTap;

  const _BlankTile({this.character, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: character != null
              ? AppDesign.primaryPurple.withValues(alpha: 0.1)
              : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: character != null
                ? AppDesign.primaryPurple.withValues(alpha: 0.4)
                : AppDesign.border,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: character != null
            ? Text(
                character!,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppDesign.textPrimary,
                ),
              )
            : Text(
                ' ',
                style: TextStyle(
                  fontSize: 18,
                  color: AppDesign.textTertiary.withValues(alpha: 0.5),
                ),
              ),
      ),
    );
  }
}

class _LetterChip extends StatelessWidget {
  final String letter;
  final VoidCallback onTap;

  const _LetterChip({required this.letter, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppDesign.primaryPurple.withValues(alpha: 0.15),
              AppDesign.primaryPurple.withValues(alpha: 0.08),
            ],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppDesign.primaryPurple.withValues(alpha: 0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: AppDesign.primaryPurple.withValues(alpha: 0.12),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          letter,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppDesign.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _GameButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;

  const _GameButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: enabled
                ? color.withValues(alpha: 0.12)
                : AppDesign.bgGray,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: enabled
                  ? color.withValues(alpha: 0.35)
                  : AppDesign.border,
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 22,
                color: enabled ? color : AppDesign.textTertiary,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: enabled ? color : AppDesign.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
