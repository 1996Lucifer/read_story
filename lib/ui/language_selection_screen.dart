import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:read_story/util/extension.dart';

import '../design_system.dart';
import '../services/language_service.dart';
import '../services/tts_service.dart';
import '../tutor_state.dart';
import '../widgets/corner_blob.dart';
import 'tutorial_screen.dart';

class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({super.key});

  @override
  State<LanguageSelectionScreen> createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  final LanguageService _languageService = LanguageService();
  final TtsService _ttsService = TtsService();
  String _selectedLanguage = '';
  TutorState _tutorState = TutorState.idle;
  String _tutorMessage = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _greetUser());
  }

  Future<void> _greetUser() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;

    setState(() {
      _tutorState = TutorState.thinking;
      _tutorMessage = 'नमस्ते!';
      _selectedLanguage = 'sa';
    });

    await _ttsService.initialize(
      language: 'hi-IN',
      speechRate: 0.35,
      pitch: 1.0,
      volume: 1.0,
    );

    await _ttsService.speak('नमस्ते! भवती भाषां चिनोतु');
  }

  void _selectLanguage(String languageCode) {
    setState(() {
      _selectedLanguage = languageCode;
      if (languageCode == 'hi') {
        _tutorMessage = 'बहुत अच्छा!';
      } else {
        _tutorMessage = 'उत्तमम्!';
      }
    });
  }

  Future<void> _confirmLanguageAndProceed() async {
    String greeting;
    String ttsLang;
    if (_selectedLanguage == 'hi') {
      greeting = 'बहुत अच्छा! आओ सीखना शुरू करें।';
      ttsLang = 'hi-IN';
    } else {
      greeting = 'उत्तमम्! आगच्छतु, शिक्षामः।';
      ttsLang = 'hi-IN';
    }

    setState(() => _tutorState = TutorState.thinking);

    await _ttsService.initialize(
      language: ttsLang,
      speechRate: 0.35,
      pitch: 1.0,
      volume: 1.0,
    );

    await _ttsService.speak(greeting);

    if (!mounted) return;
    await _languageService.changeLanguage(_selectedLanguage, context);

    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const TutorialScreen(),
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
    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
        // floatingCircles: const [
        //   ScreenFloatingCircle(top: 200, left: -25, size: 60, opacity: 0.12),
        // ],
        child: Stack(
          children: [
            // Main content
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 80, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title with green accent
                    RichText(
                      text: const TextSpan(
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          height: 1.3,
                        ),
                        children: [
                          TextSpan(
                            text: 'Choose Your\n',
                            style: TextStyle(color: AppDesign.textPrimary),
                          ),
                          TextSpan(
                            text: 'Language',
                            style: TextStyle(color: AppDesign.primaryPurple),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'अपनी भाषा चुनें • भवतः भाषां चिनोतु',
                      style: TextStyle(
                        fontSize: 14,
                        color: AppDesign.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 40),

                    // Language cards
                    _buildLanguageCard(
                      languageCode: 'sa',
                      title: 'संस्कृतम्',
                      subtitle: 'Sanskrit',
                      description: 'पठनं शिक्षितुं आरभत',
                      flag: 'ॐ',
                    ),
                    const SizedBox(height: 16),

                    _buildLanguageCard(
                      languageCode: 'hi',
                      title: 'हिंदी',
                      subtitle: 'Hindi',
                      description: 'पढ़ना सीखना शुरू करें',
                      flag: 'क',
                    ),

                    const Spacer(),

                    // Continue button
                    if (_selectedLanguage.isNotEmpty)
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.0, end: 1.0),
                        duration: const Duration(milliseconds: 300),
                        builder: (context, value, child) {
                          return Transform.translate(
                            offset: Offset(0, 20 * (1 - value)),
                            child: Opacity(
                              opacity: value,
                              child: child,
                            ),
                          );
                        },
                        child: GestureDetector(
                          onTap: _confirmLanguageAndProceed,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppDesign.primaryPurple,
                                  AppDesign.primaryPurple
                                      .withValues(alpha: 0.85),
                                ],
                              ),
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: AppDesign.primaryPurple
                                      .withValues(alpha: 0.4),
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  _selectedLanguage == 'hi'
                                      ? 'आगे बढ़ें'
                                      : 'अग्रे गच्छतु',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.arrow_forward_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),

            // Tutor at bottom right
            Positioned(
              bottom: 20,
              right: 10,
              child: GestureDetector(
                onTap: _greetUser,
                child: SizedBox(
                  width: 150,
                  height: 150,
                  child: Stack(
                    children: [
                      Lottie.asset(
                        _tutorState == TutorState.thinking
                            ? 'assets/animations/tutor/speaking.lottie'
                            : 'assets/animations/tutor/idle.lottie',
                        width: 150,
                        height: 150,
                        fit: BoxFit.contain,
                        decoder: customDecoder,
                      ),
                      if (_tutorMessage.isNotEmpty)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 100),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              _tutorMessage,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppDesign.primaryPurple,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageCard({
    required String languageCode,
    required String title,
    required String subtitle,
    required String description,
    required String flag,
  }) {
    final isSelected = _selectedLanguage == languageCode;

    return GestureDetector(
      onTap: () => _selectLanguage(languageCode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected
              ? AppDesign.primaryPurple.withValues(alpha: 0.08)
              : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
            width: isSelected ? 2 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? AppDesign.primaryPurple.withValues(alpha: 0.15)
                  : Colors.black.withValues(alpha: 0.04),
              blurRadius: isSelected ? 20 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Flag/Icon
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppDesign.primaryPurple.withValues(alpha: 0.15)
                    : AppDesign.bgGray,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Center(
                child: Text(
                  flag,
                  style: TextStyle(
                    fontSize: 28,
                    color: isSelected
                        ? AppDesign.primaryPurple
                        : AppDesign.textPrimary,
                  ),
                ),
              ),
            ),

            const SizedBox(width: 16),

            // Text
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? AppDesign.primaryPurple
                              : AppDesign.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '($subtitle)',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppDesign.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppDesign.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            // Check icon
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: isSelected ? AppDesign.primaryPurple : AppDesign.border,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check,
                color: Colors.white,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
