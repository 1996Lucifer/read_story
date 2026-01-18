import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:read_story/util/extension.dart';

import '../design_system.dart';
import '../l10n/app_localizations.dart';
import '../services/language_service.dart';
import '../services/preferences_service.dart';
import '../services/tts_service.dart';
import '../services/user_stats_service.dart';
import '../tutor_state.dart';
import '../widgets/reading_tutor.dart';
import 'home_screen.dart';

/// Tutorial screen that explains the color-coded scoring system
class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final TtsService _ttsService = TtsService();
  final LanguageService _languageService = LanguageService();
  TutorState _tutorState = TutorState.idle;
  String _tutorMessage = '';
  bool _isTtsSpeaking = false;
  int _currentStep = 0;
  bool _canSkip = false;
  String _currentLanguageCode = 'en';
  List<_TutorialStep> _steps = [];

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _initializeTutorial());
  }

  Future<void> _initializeTutorial() async {
    // Load current language
    final locale = await _languageService.loadSavedLanguage();
    setState(() {
      _currentLanguageCode = locale.languageCode;
    });

    // Wait for localization to be ready and MaterialApp to rebuild with new locale
    await Future.delayed(const Duration(milliseconds: 300));

    if (!mounted) return;

    // Initialize steps with localized strings
    final l10n = AppLocalizations.of(context);
    if (l10n != null) {
      _steps = [
        _TutorialStep(
          title: l10n.tutorialStep1Title,
          description: l10n.tutorialStep1Desc,
          message: l10n.tutorialStep1Msg,
          icon: Icons.waving_hand,
          color: const Color(0xFF8B5CF6),
        ),
        _TutorialStep(
          title: l10n.tutorialStep2Title,
          description: l10n.tutorialStep2Desc,
          message: l10n.tutorialStep2Msg,
          icon: Icons.linear_scale,
          color: const Color(0xFF8B5CF6),
        ),
        _TutorialStep(
          title: l10n.tutorialStep3Title,
          description: l10n.tutorialStep3Desc,
          message: l10n.tutorialStep3Msg,
          icon: Icons.mic,
          color: const Color(0xFFF97316),
        ),
        _TutorialStep(
          title: l10n.tutorialStep4Title,
          description: l10n.tutorialStep4Desc,
          message: l10n.tutorialStep4Msg,
          icon: Icons.check_circle,
          color: const Color(0xFF10B981),
        ),
        _TutorialStep(
          title: l10n.tutorialStep5Title,
          description: l10n.tutorialStep5Desc,
          message: l10n.tutorialStep5Msg,
          icon: Icons.help,
          color: const Color(0xFFEF4444),
        ),
        _TutorialStep(
          title: l10n.tutorialStep6Title,
          description: l10n.tutorialStep6Desc,
          message: l10n.tutorialStep6Msg,
          icon: Icons.auto_stories,
          color: const Color(0xFF8B5CF6),
        ),
      ];
    }

    await _startTutorial();
  }

  Future<void> _startTutorial() async {
    // Determine TTS language based on selected language
    String ttsLanguage;
    switch (_currentLanguageCode) {
      case 'hi':
        ttsLanguage = 'hi-IN';
        break;
      case 'sa':
        ttsLanguage = 'hi-IN'; // Sanskrit uses Hindi TTS
        break;
      default:
        ttsLanguage = 'en-US';
    }

    // TTS is already initialized globally in main.dart
    // Just set up the callbacks for this screen
    _ttsService.initialize(
      language: ttsLanguage,
      speechRate: 0.35,
      pitch: 1.0,
      volume: 1.0,
      onStart: () {
        if (mounted) {
          setState(() {
            _isTtsSpeaking = true;
          });
        }
      },
      onComplete: () {
        if (mounted) {
          setState(() {
            _isTtsSpeaking = false;
            _canSkip = true; // Allow skipping after first message completes
          });
        }
      },
      onError: (msg) {
        if (mounted) {
          setState(() {
            _isTtsSpeaking = false;
            _canSkip = true;
          });
        }
      },
    );

    // Start with first step
    await _speakCurrentStep();
  }

  Future<void> _speakCurrentStep() async {
    if (_currentStep >= _steps.length) return;

    final step = _steps[_currentStep];
    setState(() {
      _tutorState = TutorState.thinking;
      _tutorMessage = step.title;
    });

    await _ttsService.speak(step.message);
  }

  Future<void> _nextStep() async {
    if (_currentStep < _steps.length - 1) {
      setState(() {
        _currentStep++;
        _canSkip = false; // Disable skip button until speech completes
      });
      await _speakCurrentStep();
    } else {
      // Tutorial complete, mark as completed and navigate to story selection
      await _completeTutorial();
    }
  }

  Future<void> _skipToEnd() async {
    if (!_canSkip) return;
    _ttsService.stop();
    await _completeTutorial();
  }

  Future<void> _completeTutorial() async {
    // Mark tutorial as completed so it won't show again
    final prefsService = PreferencesService();
    await prefsService.markTutorialCompleted();

    // Sync to Firestore
    final userStatsService = UserStatsService();
    await userStatsService.markTutorialCompleted();

    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const HomeScreen(),
        ),
      );
    }
  }

  Future<LottieComposition?> customDecoder(List<int> bytes) {
    return LottieComposition.decodeZip(
      bytes,
      filePicker: (files) => files.firstWhereOrNull(
        (f) => f.name.endsWith('.json') && f.name != 'manifest.json',
      ),
    );
  }

  @override
  void dispose() {
    _ttsService.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_steps.isEmpty) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final l10n = AppLocalizations.of(context)!;
    final currentStep = _steps[_currentStep];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppDesign.backgroundGradient,
        ),
        child: SafeArea(
          child: Stack(
            children: [
              // Main content
              Column(
                children: [
                  // Header with progress
                  _buildHeader(),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          // Animated icon
                          TweenAnimationBuilder<double>(
                            key: ValueKey(_currentStep),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.elasticOut,
                            builder: (context, value, child) {
                              return Transform.scale(
                                scale: value,
                                child: child,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(32),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    currentStep.color.withValues(alpha: 0.2),
                                    currentStep.color.withValues(alpha: 0.1),
                                  ],
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  width: 4,
                                  color: currentStep.color,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: currentStep.color
                                        .withValues(alpha: 0.3),
                                    blurRadius: 30,
                                    spreadRadius: 5,
                                  ),
                                  BoxShadow(
                                    color: Colors.white.withValues(alpha: 0.8),
                                    blurRadius: 10,
                                    spreadRadius: -5,
                                    offset: const Offset(-5, -5),
                                  ),
                                ],
                              ),
                              child: Icon(
                                currentStep.icon,
                                size: 60,
                                color: currentStep.color,
                              ),
                            ),
                          ),

                          const SizedBox(height: 40),

                          // Title
                          TweenAnimationBuilder<double>(
                            key: ValueKey('title_$_currentStep'),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 400),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 20 * (1 - value)),
                                  child: child,
                                ),
                              );
                            },
                            child: Text(
                              currentStep.title,
                              style: TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: currentStep.color,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),

                          const SizedBox(height: 32),

                          // Description card
                          TweenAnimationBuilder<double>(
                            key: ValueKey('desc_$_currentStep'),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 500),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 20 * (1 - value)),
                                  child: child,
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.08),
                                    blurRadius: 20,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    currentStep.description,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      color: Color(0xFF1E293B),
                                      height: 1.6,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  // Show visual example for color-related steps
                                  if (_currentStep >= 1 && _currentStep <= 4)
                                    _buildColorExample(),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 48),

                          // // Next button
                          // SizedBox(
                          //   width: 70,
                          //   child: ElevatedButton(
                          //     onPressed: _isTtsSpeaking ? null : _nextStep,
                          //     style: ElevatedButton.styleFrom(
                          //       backgroundColor: currentStep.color,
                          //       foregroundColor: Colors.white,
                          //       padding:
                          //           const EdgeInsets.symmetric(vertical: 18),
                          //       shape: RoundedRectangleBorder(
                          //         borderRadius: BorderRadius.circular(16),
                          //       ),
                          //       elevation: 0,
                          //       disabledBackgroundColor:
                          //           currentStep.color.withValues(alpha: 0.5),
                          //     ),
                          //     child: Text(
                          //       _currentStep < _steps.length - 1
                          //           ? 'अगला (Next)'
                          //           : 'शुरू करें (Start)',
                          //       style: const TextStyle(
                          //         fontSize: 18,
                          //         fontWeight: FontWeight.bold,
                          //       ),
                          //     ),
                          //   ),
                          // ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // Tutor overlay at bottom right
              Positioned(
                bottom: 30,
                left: 16,
                child: // Next button
                    GestureDetector(
                  onTap: _isTtsSpeaking ? null : _nextStep,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOutCubic,
                    width: 140,
                    padding: const EdgeInsets.symmetric(
                        vertical: 18, horizontal: 24),
                    decoration: BoxDecoration(
                      gradient: _isTtsSpeaking
                          ? LinearGradient(
                              colors: [
                                currentStep.color.withValues(alpha: 0.5),
                                currentStep.color.withValues(alpha: 0.4),
                              ],
                            )
                          : LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                currentStep.color,
                                currentStep.color.withValues(alpha: 0.8),
                              ],
                            ),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 1.5,
                      ),
                      boxShadow: _isTtsSpeaking
                          ? null
                          : [
                              BoxShadow(
                                color: currentStep.color.withValues(alpha: 0.4),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                                spreadRadius: 2,
                              ),
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                    ),
                    child: Text(
                      _currentStep < _steps.length - 1 ? l10n.next : l10n.start,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: ReadingTutor(
                  state: _tutorState,
                  message: _tutorMessage,
                  onTap: () {
                    // Replay current step
                    _speakCurrentStep();
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildColorExample() {
    // Show appropriate example based on current step
    switch (_currentStep) {
      case 1: // Current word (purple with underline)
        return Text(
          'राम',
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: _steps[_currentStep].color,
            decoration: TextDecoration.underline,
            decorationColor: _steps[_currentStep].color,
            decorationThickness: 3,
          ),
        );
      case 2: // While speaking (show progression)
        return Wrap(
          spacing: 16,
          alignment: WrapAlignment.center,
          children: [
            _buildExampleWord('राम', const Color(0xFFEF4444), false),
            const Icon(Icons.arrow_forward, size: 20, color: Color(0xFF94A3B8)),
            _buildExampleWord('राम', const Color(0xFFF97316), false),
            const Icon(Icons.arrow_forward, size: 20, color: Color(0xFF94A3B8)),
            _buildExampleWord('राम', const Color(0xFF10B981), false),
          ],
        );
      case 3: // Correct (green)
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildExampleWord('राम', const Color(0xFF10B981), false),
            const SizedBox(width: 8),
            const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 28),
          ],
        );
      case 4: // Help needed (red with question mark)
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildExampleWord('कठिन', const Color(0xFFEF4444), true),
            const SizedBox(width: 8),
            const Icon(Icons.help_outline, color: Color(0xFFEF4444), size: 28),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildExampleWord(String word, Color color, bool showUnderline) {
    return Text(
      word,
      style: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: color,
        decoration:
            showUnderline ? TextDecoration.underline : TextDecoration.none,
        decorationColor: color,
        decorationThickness: 2,
      ),
    );
  }

  Widget _buildHeader() {
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Progress indicator
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tutorial,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (_currentStep + 1) / _steps.length,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _steps[_currentStep].color,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_currentStep + 1} / ${_steps.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),

          // Skip button
          TextButton(
            onPressed: _canSkip ? _skipToEnd : null,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF64748B),
              disabledForegroundColor: const Color(0xFFCBD5E1),
            ),
            child: Text(
              l10n.skip,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Model for a tutorial step
class _TutorialStep {
  final String title;
  final String description;
  final String message; // What the tutor says (TTS)
  final IconData icon;
  final Color color;

  const _TutorialStep({
    required this.title,
    required this.description,
    required this.message,
    required this.icon,
    required this.color,
  });
}
