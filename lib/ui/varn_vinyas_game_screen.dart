import 'dart:async';

import 'package:flutter/material.dart';
import 'package:read_story/tutor_state.dart';

import '../design_system.dart';
import '../models/story.dart';
import '../services/game_words_service.dart';
import '../services/keyboard_helper_service.dart';
import '../services/language_service.dart';
import '../services/tts_service.dart';
import '../services/tutor_message_service.dart';
import '../services/varna_decomposition_service.dart';
import '../widgets/corner_blob.dart';
import '../widgets/reading_tutor.dart';

/// Screen for Varn Vinyas Guessing Game
/// Shows decomposed varnas and user has to guess the original word
class VarnVinyasGameScreen extends StatefulWidget {
  const VarnVinyasGameScreen({super.key});

  @override
  State<VarnVinyasGameScreen> createState() => _VarnVinyasGameScreenState();
}

class _VarnVinyasGameScreenState extends State<VarnVinyasGameScreen>
    with TickerProviderStateMixin {
  final TtsService _ttsService = TtsService();
  final VarnaDecompositionService _decomposer = VarnaDecompositionService();
  final KeyboardHelperService _keyboardHelper = KeyboardHelperService();
  final LanguageService _languageService = LanguageService();
  final TextEditingController _guessController = TextEditingController();
  final FocusNode _guessFocusNode = FocusNode();
  bool _hasShownKeyboardHint = false;

  // Word list and navigation
  List<Map<String, dynamic>> _words = [];
  Map<String, dynamic>? _customWord;
  int _currentWordIndex = 0;
  int _currentLevel = 1;

  // Decomposition state
  List<VarnaResult> _decomposition = [];
  List<GlobalKey> _varnaKeys = [];
  int _highlightedVarnaIndex = -1;

  // Game state
  bool _isPlaying = false;
  TutorState _tutorState = TutorState.idle;
  bool _hasGuessed = false;
  bool _isCorrect = false;

  // Animation controllers
  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;
  late AnimationController _successController;
  late Animation<double> _successAnimation;

  @override
  void initState() {
    super.initState();

    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 10).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticIn),
    );

    _successController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _successAnimation = CurvedAnimation(
      parent: _successController,
      curve: Curves.elasticOut,
    );

    _loadWordsFromService();
  }

  Future<void> _loadWordsFromService() async {
    final words = await GameWordsService().getVarnaWords();
    if (mounted) {
      setState(() {
        _words = words;
        _loadWord();
      });
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _successController.dispose();
    _guessController.dispose();
    _guessFocusNode.dispose();
    _ttsService.stop();
    super.dispose();
  }

  void _loadWord() {
    if (_customWord != null) {
      _decomposition = _decomposer.decompose(_customWord!['word']);
    } else {
      if (_words.isEmpty) return;
      final filteredWords =
          _words.where((w) => w['level'] == _currentLevel).toList();

      if (filteredWords.isEmpty) return;

      final word = filteredWords[_currentWordIndex % filteredWords.length];
      _decomposition = _decomposer.decompose(word['word']);
    }

    setState(() {
      _varnaKeys = List.generate(_decomposition.length, (_) => GlobalKey());
      _hasGuessed = false;
      _isCorrect = false;
      _tutorState = TutorState.idle;
      _highlightedVarnaIndex = -1;
      _guessController.clear();
    });

    _shakeController.reset();
    _successController.reset();
  }

  List<Map<String, dynamic>> get _filteredWords =>
      _words.where((w) => w['level'] == _currentLevel).toList();

  Map<String, dynamic> get _currentWord {
    if (_customWord != null) return _customWord!;
    if (_filteredWords.isEmpty) {
      return {'word': '...', 'meaning': '', 'level': 1};
    }
    return _filteredWords[_currentWordIndex % _filteredWords.length];
  }

  void _nextWord() {
    if (_filteredWords.isEmpty) return;
    setState(() {
      _currentWordIndex = (_currentWordIndex + 1) % _filteredWords.length;
    });
    _loadWord();
  }

  void _previousWord() {
    if (_filteredWords.isEmpty) return;
    setState(() {
      _currentWordIndex = (_currentWordIndex - 1 + _filteredWords.length) %
          _filteredWords.length;
    });
    _loadWord();
  }

  void _setLevel(int level) {
    setState(() {
      _currentLevel = level;
      _currentWordIndex = 0;
      _customWord = null;
    });
    _loadWord();
  }

  Future<void> _speakVarna(int index) async {
    if (_isPlaying || index >= _decomposition.length) return;

    setState(() {
      _isPlaying = true;
      _highlightedVarnaIndex = index;
    });

    try {
      await _ttsService.setLanguage('hi-IN');
      await _ttsService.speak(_decomposition[index].varna);
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _highlightedVarnaIndex = -1;
        });
      }
    }
  }

  Future<void> _speakWord() async {
    if (_isPlaying) return;

    setState(() {
      _isPlaying = true;
      _tutorState = TutorState.speaking;
    });

    try {
      await _ttsService.setLanguage('hi-IN');
      await _ttsService.speak(_currentWord['word']);
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _tutorState = _hasGuessed
              ? (_isCorrect ? TutorState.correct : TutorState.idle)
              : TutorState.idle;
        });
      }
    }
  }

  void _checkGuess() {
    final guess = _guessController.text.trim();
    if (guess.isEmpty) return;

    final correctWord = _currentWord['word'];
    final isCorrect = guess == correctWord;

    if (isCorrect) {
      setState(() {
        _hasGuessed = true;
        _isCorrect = true;
        _tutorState = TutorState.correct;
      });
      _successController.forward();
      _speakEncouragement();
      _guessFocusNode.unfocus();
    } else {
      // Wrong answer - allow retry
      _shakeController.forward().then((_) => _shakeController.reverse());
      _speakWrongAnswerEncouragement();
      // Clear the input to allow retry
      _guessController.clear();
      // Keep focus so user can try again immediately
    }
  }

  Future<void> _speakEncouragement() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;

    // Get current language for message selection
    final languageService = LanguageService();
    final languageCode = languageService.currentLocale?.languageCode ?? 'hi';
    final storyLanguage =
        languageCode == 'sa' ? StoryLanguage.sanskrit : StoryLanguage.hindi;

    // Get language-appropriate encouragement
    final encouragement =
        TutorMessageService.getWordCorrectMessage(storyLanguage);

    setState(() {
      _isPlaying = true;
      _tutorState = TutorState.speaking;
    });

    try {
      // Use same voice as other methods (hi-IN) for consistency
      await _ttsService.setLanguage('hi-IN');
      await _ttsService.speak(encouragement);
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _tutorState = TutorState.correct;
        });
        // Auto-advance to next word after a short delay
        await Future.delayed(const Duration(milliseconds: 1500));
        if (mounted) {
          _nextWord();
        }
      }
    }
  }

  Future<void> _speakWrongAnswerEncouragement() async {
    await Future.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;

    // Get current language for message selection
    final languageService = LanguageService();
    final languageCode = languageService.currentLocale?.languageCode ?? 'hi';
    final storyLanguage =
        languageCode == 'sa' ? StoryLanguage.sanskrit : StoryLanguage.hindi;

    // Get encouraging message for wrong answer
    final encouragement =
        TutorMessageService.getEncouragingMessage(storyLanguage);

    setState(() {
      _isPlaying = true;
      _tutorState = TutorState.speaking;
    });

    try {
      // Use same voice as other methods (hi-IN) for consistency
      await _ttsService.setLanguage('hi-IN');
      await _ttsService.speak(encouragement);
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _tutorState = TutorState.idle;
        });
      }
    }
  }

  void _showHint() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.lightbulb_outline, color: AppDesign.accentOrange),
            SizedBox(width: 12),
            Text('संकेत'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'अर्थ: ${_currentWord['meaning']}',
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 12),
            Text(
              'पहला अक्षर: ${_currentWord['word'][0]}',
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ठीक है'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back_rounded,
                              color: AppDesign.textPrimary),
                          onPressed: () => Navigator.pop(context),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const Text(
                          'वर्ण-संयोग',
                          style: TextStyle(
                            color: AppDesign.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.help_outline,
                              color: AppDesign.accentOrange),
                          onPressed: _showHint,
                          tooltip: 'संकेत',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),

                  // Level selector
                  _buildLevelSelector(),

                  const SizedBox(height: 20),

                  // Reading Tutor
                  ReadingTutor(
                    state: _tutorState,
                    onTap: _speakWord,
                  ),

                  const SizedBox(height: 20),

                  // Instruction text
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      'वर्णों को जोड़कर शब्द बनाएं और Enter दबाएं',
                      style: AppDesign.bodyMedium.copyWith(
                        color: AppDesign.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Decomposition display
                  _buildDecompositionDisplay(),

                  const SizedBox(height: 24),

                  // Input field
                  _buildInputField(),

                  const SizedBox(height: 16),

                  // Result message (only for correct answer)
                  if (_hasGuessed && _isCorrect) _buildResultMessage(),

                  const SizedBox(height: 20),

                  // Navigation controls
                  _buildNavigationControls(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLevelSelector() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [1, 2, 3, 4].map((level) {
          final isSelected = _currentLevel == level;
          final labels = ['सरल', 'मात्रा', 'संयुक्त', 'कठिन'];

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: AppDesign.buildFilterChip(
              label: labels[level - 1],
              isSelected: isSelected,
              onTap: () => _setLevel(level),
              accentColor: AppDesign.accentOrange,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildDecompositionDisplay() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppDesign.bgSlate,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppDesign.border),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 12,
        children: [
          for (int i = 0; i < _decomposition.length; i++) ...[
            if (i > 0)
              const Text(
                '+',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppDesign.textSecondary,
                ),
              ),
            _buildVarnaChip(i),
          ],
        ],
      ),
    );
  }

  Widget _buildVarnaChip(int index) {
    final varna = _decomposition[index];
    final isHighlighted = _highlightedVarnaIndex == index;

    Color chipColor;
    switch (varna.type) {
      case VarnaType.vowel:
        chipColor = AppDesign.primaryGreen;
        break;
      case VarnaType.halfConsonant:
        chipColor = AppDesign.primaryPurple;
        break;
      case VarnaType.modifier:
        chipColor = AppDesign.accentOrange;
        break;
    }

    return GestureDetector(
      key: _varnaKeys[index],
      onTap: () => _speakVarna(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color:
              isHighlighted ? chipColor.withValues(alpha: 0.2) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isHighlighted ? chipColor : chipColor.withValues(alpha: 0.3),
            width: isHighlighted ? 2 : 1,
          ),
          boxShadow: isHighlighted
              ? [
                  BoxShadow(
                    color: chipColor.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          varna.varna,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: chipColor,
          ),
        ),
      ),
    );
  }

  Widget _buildInputField() {
    final languageCode = _languageService.currentLocale?.languageCode ?? 'hi';
    final hintText = _keyboardHelper.getHintText(languageCode);

    return AnimatedBuilder(
      animation: _shakeAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_shakeAnimation.value, 0),
          child: child,
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: TextField(
          controller: _guessController,
          focusNode: _guessFocusNode,
          textAlign: TextAlign.center,
          keyboardType: _keyboardHelper.getInputTypeForLanguage(languageCode),
          style: const TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: AppDesign.textPrimary,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
              color: AppDesign.textTertiary.withValues(alpha: 0.5),
            ),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color: (_hasGuessed && _isCorrect)
                    ? AppDesign.primaryGreen
                    : AppDesign.border,
                width: 2,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide(
                color: (_hasGuessed && _isCorrect)
                    ? AppDesign.primaryGreen
                    : AppDesign.border,
                width: 2,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(
                color: AppDesign.accentOrange,
                width: 2,
              ),
            ),
          ),
          onTap: () async {
            // Show keyboard guidance on first tap
            if (!_hasShownKeyboardHint) {
              _hasShownKeyboardHint = true;
              await _keyboardHelper.showKeyboardGuidance(context, languageCode);
            }
          },
          onSubmitted: (_) => _checkGuess(),
        ),
      ),
    );
  }

  Widget _buildResultMessage() {
    return ScaleTransition(
      scale: _successAnimation,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppDesign.primaryGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppDesign.primaryGreen,
              width: 2,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.check_circle,
                color: AppDesign.primaryGreen,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'बहुत बढ़िया! ✨',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppDesign.primaryGreen,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavigationControls() {
    if (_filteredWords.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: _previousWord,
            icon: const Icon(Icons.arrow_back_ios_rounded),
            color: AppDesign.textSecondary,
            iconSize: 28,
          ),
          Text(
            '${(_currentWordIndex % _filteredWords.length) + 1} / ${_filteredWords.length}',
            style: AppDesign.bodyMedium,
          ),
          IconButton(
            onPressed: _nextWord,
            icon: const Icon(Icons.arrow_forward_ios_rounded),
            color: AppDesign.textSecondary,
            iconSize: 28,
          ),
        ],
      ),
    );
  }
}
