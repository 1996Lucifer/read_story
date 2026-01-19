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
import '../widgets/corner_blob.dart';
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

  /// Theme color based on language - Hindi and Sanskrit use purple, English uses green
  Color get _themeColor {
    return (_currentLanguageCode == 'hi' || _currentLanguageCode == 'sa')
        ? AppDesign.primaryPurple
        : AppDesign.primaryPurple;
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _initializeTutorial());
  }

  Future<void> _initializeTutorial() async {
    final locale = await _languageService.loadSavedLanguage();
    setState(() {
      _currentLanguageCode = locale.languageCode;
    });

    await Future.delayed(const Duration(milliseconds: 300));

    if (!mounted) return;

    final l10n = AppLocalizations.of(context);
    if (l10n != null) {
      _steps = [
        _TutorialStep(
          title: l10n.tutorialStep1Title,
          description: l10n.tutorialStep1Desc,
          message: l10n.tutorialStep1Msg,
          icon: Icons.waving_hand,
          color: AppDesign.primaryPurple,
        ),
        _TutorialStep(
          title: l10n.tutorialStep2Title,
          description: l10n.tutorialStep2Desc,
          message: l10n.tutorialStep2Msg,
          icon: Icons.linear_scale,
          color: AppDesign.primaryPurple,
        ),
        _TutorialStep(
          title: l10n.tutorialStep3Title,
          description: l10n.tutorialStep3Desc,
          message: l10n.tutorialStep3Msg,
          icon: Icons.mic,
          color: AppDesign.accentOrange,
        ),
        _TutorialStep(
          title: l10n.tutorialStep4Title,
          description: l10n.tutorialStep4Desc,
          message: l10n.tutorialStep4Msg,
          icon: Icons.check_circle,
          color: AppDesign.primaryPurple,
        ),
        _TutorialStep(
          title: l10n.tutorialStep5Title,
          description: l10n.tutorialStep5Desc,
          message: l10n.tutorialStep5Msg,
          icon: Icons.help,
          color: AppDesign.accentRed,
        ),
        _TutorialStep(
          title: l10n.tutorialStep6Title,
          description: l10n.tutorialStep6Desc,
          message: l10n.tutorialStep6Msg,
          icon: Icons.auto_stories,
          color: AppDesign.primaryPurple,
        ),
      ];
    }

    await _startTutorial();
  }

  Future<void> _startTutorial() async {
    String ttsLanguage;
    switch (_currentLanguageCode) {
      case 'hi':
        ttsLanguage = 'hi-IN';
        break;
      case 'sa':
        ttsLanguage = 'hi-IN';
        break;
      default:
        ttsLanguage = 'en-US';
    }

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
            _canSkip = true;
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
        _canSkip = false;
      });
      await _speakCurrentStep();
    } else {
      await _completeTutorial();
    }
  }

  Future<void> _skipToEnd() async {
    if (!_canSkip) return;
    _ttsService.stop();
    await _completeTutorial();
  }

  Future<void> _completeTutorial() async {
    final prefsService = PreferencesService();
    await prefsService.markTutorialCompleted();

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
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: CircularProgressIndicator(
            color: _themeColor,
          ),
        ),
      );
    }

    final l10n = AppLocalizations.of(context)!;
    final currentStep = _steps[_currentStep];

    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: _themeColor,
        child: Stack(
          children: [
            // Main content
            SafeArea(
              child: Column(
                children: [
                  // Header with progress
                  _buildHeader(l10n),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                      child: Column(
                        children: [
                          // Animated icon
                          TweenAnimationBuilder<double>(
                            key: ValueKey(_currentStep),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.elasticOut,
                            builder: (context, value, child) {
                              return Transform.scale(
                                scale: value,
                                child: child,
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                color: currentStep.color.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  width: 3,
                                  color: currentStep.color,
                                ),
                              ),
                              child: Icon(
                                currentStep.icon,
                                size: 50,
                                color: currentStep.color,
                              ),
                            ),
                          ),

                          const SizedBox(height: 32),

                          // Title
                          TweenAnimationBuilder<double>(
                            key: ValueKey('title_$_currentStep'),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 350),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 15 * (1 - value)),
                                  child: child,
                                ),
                              );
                            },
                            child: Text(
                              currentStep.title,
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: currentStep.color,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Description card
                          TweenAnimationBuilder<double>(
                            key: ValueKey('desc_$_currentStep'),
                            tween: Tween(begin: 0.0, end: 1.0),
                            duration: const Duration(milliseconds: 400),
                            builder: (context, value, child) {
                              return Opacity(
                                opacity: value,
                                child: Transform.translate(
                                  offset: Offset(0, 15 * (1 - value)),
                                  child: child,
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: AppDesign.border),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.05),
                                    blurRadius: 15,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    currentStep.description,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: AppDesign.textPrimary,
                                      height: 1.5,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (_currentStep >= 1 && _currentStep <= 4)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 16),
                                      child: _buildColorExample(),
                                    ),
                                ],
                              ),
                            ),
                          ),

                          const Spacer(),

                          // Next button
                          GestureDetector(
                            onTap: _isTtsSpeaking ? null : _nextStep,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 150,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 18),
                                decoration: BoxDecoration(
                                  gradient: _isTtsSpeaking
                                      ? LinearGradient(
                                          colors: [
                                            currentStep.color
                                                .withValues(alpha: 0.4),
                                            currentStep.color
                                                .withValues(alpha: 0.3),
                                          ],
                                        )
                                      : LinearGradient(
                                          colors: [
                                            currentStep.color,
                                            currentStep.color
                                                .withValues(alpha: 0.85),
                                          ],
                                        ),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: _isTtsSpeaking
                                      ? null
                                      : [
                                          BoxShadow(
                                            color: currentStep.color
                                                .withValues(alpha: 0.4),
                                            blurRadius: 20,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                ),
                                child: Text(
                                  _currentStep < _steps.length - 1
                                      ? l10n.next
                                      : l10n.start,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 100),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Tutor overlay at bottom right
            Positioned(
              bottom: 0,
              right: 0,
              child: ReadingTutor(
                state: _tutorState,
                message: _tutorMessage,
                onTap: () {
                  _speakCurrentStep();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildColorExample() {
    switch (_currentStep) {
      case 1:
        return Text(
          'राम',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: _steps[_currentStep].color,
            decoration: TextDecoration.underline,
            decorationColor: _steps[_currentStep].color,
            decorationThickness: 3,
          ),
        );
      case 2:
        return Wrap(
          spacing: 12,
          alignment: WrapAlignment.center,
          children: [
            _buildExampleWord('राम', AppDesign.accentRed, false),
            const Icon(Icons.arrow_forward,
                size: 18, color: AppDesign.textTertiary),
            _buildExampleWord('राम', AppDesign.accentOrange, false),
            const Icon(Icons.arrow_forward,
                size: 18, color: AppDesign.textTertiary),
            _buildExampleWord('राम', AppDesign.primaryGreen, false),
          ],
        );
      case 3:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildExampleWord('राम', AppDesign.primaryGreen, false),
            const SizedBox(width: 8),
            const Icon(Icons.check_circle,
                color: AppDesign.primaryGreen, size: 26),
          ],
        );
      case 4:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildExampleWord('कठिन', AppDesign.accentRed, true),
            const SizedBox(width: 8),
            const Icon(Icons.help_outline,
                color: AppDesign.accentRed, size: 26),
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
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: color,
        decoration:
            showUnderline ? TextDecoration.underline : TextDecoration.none,
        decorationColor: color,
        decorationThickness: 2,
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 60, 20, 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.tutorial,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppDesign.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (_currentStep + 1) / _steps.length,
                    minHeight: 6,
                    backgroundColor: AppDesign.border,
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
                    color: AppDesign.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          TextButton(
            onPressed: _canSkip ? _skipToEnd : null,
            style: TextButton.styleFrom(
              foregroundColor: AppDesign.textSecondary,
              disabledForegroundColor:
                  AppDesign.textTertiary.withValues(alpha: 0.5),
            ),
            child: Text(
              l10n.skip,
              style: const TextStyle(
                fontSize: 15,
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
  final String message;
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
