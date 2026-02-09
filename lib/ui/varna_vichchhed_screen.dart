import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:read_story/read_along_channel.dart';
import 'package:read_story/tutor_state.dart';

import '../design_system.dart';
import '../services/game_words_service.dart';
import '../services/keyboard_helper_service.dart';
import '../services/language_service.dart';
import '../services/tts_service.dart';
import '../services/varna_decomposition_service.dart';
import '../widgets/corner_blob.dart';
import '../widgets/reading_tutor.dart';

/// Screen for practicing Varna Vichchhed (वर्ण-विच्छेद)
/// Teaches users to break words into constituent sounds
class VarnaVichchhedScreen extends StatefulWidget {
  const VarnaVichchhedScreen({super.key});

  @override
  State<VarnaVichchhedScreen> createState() => _VarnaVichchhedScreenState();
}

class _VarnaVichchhedScreenState extends State<VarnaVichchhedScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final TtsService _ttsService = TtsService();
  final VarnaDecompositionService _decomposer = VarnaDecompositionService();
  final KeyboardHelperService _keyboardHelper = KeyboardHelperService();
  final LanguageService _languageService = LanguageService();

  // Word list and navigation
  List<Map<String, dynamic>> _words = [];
  Map<String, dynamic>? _customWord; // For user-entered words
  int _currentWordIndex = 0;
  int _currentLevel = 1;
  final TextEditingController _inputController = TextEditingController();

  // Decomposition state
  List<VarnaResult> _decomposition = [];
  List<GlobalKey> _varnaKeys = [];
  int _currentVarnaIndex = 0;
  bool _showDecomposition = false;

  // Animation controllers
  late AnimationController _revealController;
  late Animation<double> _revealAnimation;

  // ASR State
  bool _isListening = false;
  bool _isDisposed = false;
  bool _isPlaying = false;
  TutorState _tutorState = TutorState.idle;
  StreamSubscription? _sub;

  // Practice mode
  bool _isPracticeMode = false;
  final Set<int> _completedVarnas = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _revealController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _revealAnimation = CurvedAnimation(
      parent: _revealController,
      curve: Curves.easeOutBack,
    );

    // Load initial words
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _stopListening();
      _ttsService.stop();
    } else if (state == AppLifecycleState.resumed && _isPracticeMode) {
      _startListening();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _isListening = false;
    WidgetsBinding.instance.removeObserver(this);
    _revealController.dispose();
    _sub?.cancel();
    _ttsService.stop();
    ReadAlongChannel.stop();
    super.dispose();
  }

  void _loadWord() {
    if (_customWord != null) {
      _decomposition = _decomposer.decompose(_customWord!['word']);
    } else {
      if (_words.isEmpty) return;
      final filteredWords =
          _words.where((w) => w['level'] == _currentLevel).toList();

      // Handle edge case where no words exist for level (though unlikely with default service)
      if (filteredWords.isEmpty) {
        // fall back to all words or show empty state if needed, but for now just return
        return;
      }

      final word = filteredWords[_currentWordIndex % filteredWords.length];
      _decomposition = _decomposer.decompose(word['word']);
    }

    setState(() {
      _showDecomposition = false;
      _currentVarnaIndex = 0;
      _completedVarnas.clear();
      _varnaKeys = List.generate(_decomposition.length, (_) => GlobalKey());
    });

    _revealController.reset();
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
    if (_isPracticeMode) {
      _updateASRTargets();
    }
  }

  void _previousWord() {
    if (_filteredWords.isEmpty) return;
    setState(() {
      _currentWordIndex = (_currentWordIndex - 1 + _filteredWords.length) %
          _filteredWords.length;
    });
    _loadWord();
    if (_isPracticeMode) {
      _updateASRTargets();
    }
  }

  void _setLevel(int level) {
    setState(() {
      _currentLevel = level;
      _currentWordIndex = 0;
      _customWord = null; // Exit custom mode when changing level
    });
    _loadWord();
    if (_isPracticeMode) {
      _updateASRTargets();
    }
  }

  void _submitCustomWord(String text) {
    final input = text.trim();
    if (input.isEmpty) return;

    // Validate input (Devanagari check) - simplistic check for now
    // Assuming user has Hindi keyboard active or pasting.

    setState(() {
      _customWord = {
        'word': input,
        'meaning': 'Custom Word',
        'level': 0 // Custom
      };
      _inputController.clear();

      // Reset state for new word
      _showDecomposition = false;
      _currentVarnaIndex = 0;
      _completedVarnas.clear();
    });

    _loadWord();
    _revealController.reset();
    if (_isPracticeMode) {
      _updateASRTargets();
    }
  }

  void _showCustomInputDialog() {
    final languageCode = _languageService.currentLocale?.languageCode ?? 'hi';
    final placeholder = _keyboardHelper.getCustomWordPlaceholder(languageCode);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Custom Word'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter a Hindi word to see its varna decomposition.',
              style: TextStyle(fontSize: 14, color: AppDesign.textSecondary),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _inputController,
              keyboardType:
                  _keyboardHelper.getInputTypeForLanguage(languageCode),
              decoration: InputDecoration(
                hintText: placeholder,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              onTap: () async {
                // Show keyboard guidance when opening custom word dialog
                await _keyboardHelper.showKeyboardGuidance(
                    context, languageCode);
              },
              onSubmitted: (val) {
                Navigator.pop(context);
                _submitCustomWord(val);
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              _submitCustomWord(_inputController.text);
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppDesign.primaryPurple,
            ),
            child: const Text('Analyze'),
          ),
        ],
      ),
    );
  }

  void _exitCustomMode() {
    setState(() {
      _customWord = null;
    });
    _loadWord();
    if (_isPracticeMode) {
      _updateASRTargets();
    }
  }

  Future<void> _revealDecomposition() async {
    setState(() {
      _showDecomposition = true;
    });
    await _revealController.forward();

    // Auto-speak the decomposition
    await _speakDecomposition();
  }

  Future<void> _speakDecomposition() async {
    if (_isPlaying) return;

    setState(() {
      _isPlaying = true;
    });

    try {
      await _ttsService.setLanguage('hi-IN');

      // First speak the full word
      await _ttsService.speak(_currentWord['word']);
      await Future.delayed(const Duration(milliseconds: 500));

      // Then speak each varna
      for (int i = 0; i < _decomposition.length; i++) {
        if (_isDisposed) break;
        setState(() {
          _currentVarnaIndex = i;
        });
        _scrollToVarna(i);
        await _ttsService.speak(_decomposition[i].varna);
        await Future.delayed(const Duration(milliseconds: 300));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _currentVarnaIndex = -1;
        });
      }
    }
  }

  Future<void> _speakVarna(int index) async {
    if (_isPlaying || index >= _decomposition.length) return;

    setState(() {
      _isPlaying = true;
      _currentVarnaIndex = index;
    });
    _scrollToVarna(index);

    try {
      await _ttsService.setLanguage('hi-IN');
      await _ttsService.speak(_decomposition[index].varna);
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
        });
      }
    }
  }

  void _scrollToVarna(int index) {
    if (index >= 0 && index < _varnaKeys.length) {
      final key = _varnaKeys[index];
      if (key.currentContext != null) {
        Scrollable.ensureVisible(
          key.currentContext!,
          duration: const Duration(milliseconds: 300),
          alignment: 0.5, // Center the item
          curve: Curves.easeInOut,
        );
      }
    }
  }

  // ==================== PRACTICE MODE ====================

  Future<void> _togglePracticeMode() async {
    if (_isPracticeMode) {
      await _stopListening();
      setState(() {
        _isPracticeMode = false;
        _completedVarnas.clear();
        _currentVarnaIndex = 0;
      });
    } else {
      // Ensure decomposition is visible first
      if (!_showDecomposition) {
        await _revealDecomposition();
      }
      setState(() {
        _isPracticeMode = true;
        _completedVarnas.clear();
        _currentVarnaIndex = 0;
      });
      await _startListening();
    }
  }

  Future<void> _startListening() async {
    if (_isListening || _isDisposed) return;

    final status = await Permission.microphone.status;
    if (!status.isGranted) {
      final result = await Permission.microphone.request();
      if (!result.isGranted) return;
    }

    if (_isDisposed || !mounted) return;

    setState(() {
      _isListening = true;
      _tutorState = TutorState.listening;
    });

    try {
      await ReadAlongChannel.start();
    } catch (e) {
      debugPrint("Error starting ASR: $e");
    }

    if (_isDisposed || !mounted) {
      ReadAlongChannel.stop();
      return;
    }

    _updateASRTargets();
    _sub = ReadAlongChannel.scores().listen(_processASREvent);
  }

  Future<void> _stopListening() async {
    _sub?.cancel();
    if (_isListening) {
      await ReadAlongChannel.stop();
    }

    if (mounted && !_isDisposed) {
      setState(() {
        _isListening = false;
        _tutorState = TutorState.idle;
      });
    }
  }

  void _updateASRTargets() {
    if (!_isListening || _isDisposed || _decomposition.isEmpty) return;

    // Set all varnas as targets
    final targets = _decomposition.map((v) => v.varna).toList();
    ReadAlongChannel.setTargetWords(targets, language: 'hindi');
    ReadAlongChannel.setCurrentWordIndex(_currentVarnaIndex);
    ReadAlongChannel.clearBuffer();
  }

  void _processASREvent(Map<String, dynamic> event) {
    if (!_isListening || !_isPracticeMode) return;
    if (_isPlaying) return;
    if (_tutorState == TutorState.correct) return;

    final scoresList = (event['scores'] as List<dynamic>?)
        ?.map((e) => (e as num).toDouble())
        .toList();

    if (scoresList != null && _currentVarnaIndex < scoresList.length) {
      final score = scoresList[_currentVarnaIndex];
      if (score >= 0.6) {
        _onVarnaCorrect();
      }
    }
  }

  Future<void> _onVarnaCorrect() async {
    setState(() {
      _tutorState = TutorState.correct;
      _completedVarnas.add(_currentVarnaIndex);
    });

    await Future.delayed(const Duration(milliseconds: 800));

    if (mounted && _isPracticeMode) {
      // Move to next varna
      if (_currentVarnaIndex < _decomposition.length - 1) {
        setState(() {
          _currentVarnaIndex++;
          _tutorState = TutorState.listening;
        });
        _scrollToVarna(_currentVarnaIndex);
        ReadAlongChannel.setCurrentWordIndex(_currentVarnaIndex);
        ReadAlongChannel.clearBuffer();
      } else {
        // All varnas completed!
        setState(() {
          _tutorState = TutorState.idle;
        });
        await _showCompletionDialog();
      }
    }
  }

  Future<void> _showCompletionDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.celebration_rounded, color: AppDesign.primaryGreen),
            SizedBox(width: 12),
            Text('शाबाश! 🎉'),
          ],
        ),
        content: Text(
          '${_currentWord['word']} का वर्ण-विच्छेद सही है!\n\n'
          '${_decomposer.getDecompositionString(_currentWord['word'])}',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _nextWord();
            },
            child: const Text('अगला शब्द'),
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
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Column(
                  children: [
                    // Custom Header
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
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
                            'वर्ण-विन्यास',
                            style: TextStyle(
                              color: AppDesign.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                            ),
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: Icon(
                                  _isPracticeMode
                                      ? Icons.mic_off_rounded
                                      : Icons.mic_rounded,
                                  color: _isPracticeMode
                                      ? AppDesign.primaryGreen
                                      : AppDesign.textSecondary,
                                ),
                                onPressed: _togglePracticeMode,
                                tooltip: _isPracticeMode
                                    ? 'Stop Practice'
                                    : 'Start Practice',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                              const SizedBox(width: 16),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline,
                                    color: AppDesign.primaryPurple),
                                onPressed: _showCustomInputDialog,
                                tooltip: 'Add Custom Word',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Level selector
                    _buildLevelSelector(),

                    const SizedBox(height: 20),

                    const SizedBox(height: 20),

                    // Reading Tutor (Always visible now)
                    ReadingTutor(
                      state: _tutorState == TutorState.idle && _isPlaying
                          ? TutorState.speaking
                          : _tutorState,
                      onTap: () => _speakDecomposition(),
                    ),

                    const SizedBox(height: 20),

                    // Word card
                    _buildWordCard(),

                    const SizedBox(height: 24),

                    // Decomposition display
                    if (_showDecomposition) _buildDecompositionDisplay(),

                    const SizedBox(height: 20),

                    // Reveal button (when decomposition not shown)
                    if (!_showDecomposition)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: AppDesign.buildButton(
                          text: 'विच्छेद देखें',
                          onPressed: _revealDecomposition,
                          color: AppDesign.primaryPurple,
                          icon: Icons.visibility_rounded,
                        ),
                      ),

                    const Spacer(),

                    // Navigation and controls
                    _buildNavigationControls(),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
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
              accentColor: AppDesign.primaryPurple,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildWordCard() {
    final word = _currentWord;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GestureDetector(
          onTap: () async {
            await _ttsService.setLanguage('hi-IN');
            await _ttsService.speak(word['word']);
          },
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 32),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              gradient: AppDesign.cardGradient(),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: _customWord != null
                    ? AppDesign.accentOrange.withValues(alpha: 0.5)
                    : AppDesign.primaryPurple.withValues(alpha: 0.2),
                width: 2,
              ),
              boxShadow: AppDesign.mediumShadow(_customWord != null
                  ? AppDesign.accentOrange
                  : AppDesign.primaryPurple),
            ),
            child: Column(
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    word['word'],
                    style: const TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.bold,
                      color: AppDesign.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  word['meaning'],
                  style: TextStyle(
                    fontSize: 16,
                    color: AppDesign.textSecondary.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_customWord != null)
          Positioned(
            top: -10,
            right: 20,
            child: IconButton(
              onPressed: _exitCustomMode,
              icon: const Icon(Icons.close, color: Colors.white),
              style: IconButton.styleFrom(
                backgroundColor: Colors.red,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDecompositionDisplay() {
    return AnimatedBuilder(
      animation: _revealAnimation,
      builder: (context, child) {
        // Clamp opacity to valid range (easeOutBack can overshoot)
        final opacity = _revealAnimation.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: 0.8 + (0.2 * _revealAnimation.value),
            child: child,
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppDesign.bgSlate,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppDesign.border),
        ),
        child: Column(
          children: [
            // Decomposition formula
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < _decomposition.length; i++) ...[
                    if (i > 0)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          '+',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppDesign.textSecondary,
                          ),
                        ),
                      ),
                    _buildVarnaChip(i),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Speak again button
            TextButton.icon(
              onPressed: _isPlaying ? null : _speakDecomposition,
              icon: Icon(
                _isPlaying ? Icons.hourglass_top : Icons.volume_up_rounded,
                size: 18,
              ),
              label: Text(_isPlaying ? 'बोल रहा है...' : 'फिर से सुनें'),
            ),

            // // Practice mode hint
            // if (!_isPracticeMode)
            //   Padding(
            //     padding: const EdgeInsets.only(top: 8),
            //     child: Row(
            //       mainAxisAlignment: MainAxisAlignment.center,
            //       children: [
            //         Icon(Icons.lightbulb_outline,
            //             size: 16, color: AppDesign.accentOrange),
            //         const SizedBox(width: 8),
            //         Text(
            //           'माइक बटन दबाकर अभ्यास करें',
            //           style: TextStyle(
            //             fontSize: 12,
            //             color: AppDesign.accentOrange,
            //           ),
            //         ),
            //       ],
            //     ),
            //   ),
          ],
        ),
      ),
    );
  }

  Widget _buildVarnaChip(int index) {
    final varna = _decomposition[index];
    final isActive = _currentVarnaIndex == index;
    final isCompleted = _completedVarnas.contains(index);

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
          color: isCompleted
              ? AppDesign.primaryGreen.withValues(alpha: 0.2)
              : isActive
                  ? chipColor.withValues(alpha: 0.2)
                  : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isCompleted
                ? AppDesign.primaryGreen
                : isActive
                    ? chipColor
                    : chipColor.withValues(alpha: 0.3),
            width: isActive || isCompleted ? 2 : 1,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: chipColor.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              varna.varna,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: isCompleted ? AppDesign.primaryGreen : chipColor,
              ),
            ),
            if (isCompleted)
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Icon(Icons.check_circle,
                    size: 18, color: AppDesign.primaryGreen),
              ),
          ],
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
