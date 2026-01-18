import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:read_story/util/extension.dart';

import '../design_system.dart';
import '../services/language_service.dart';
import '../services/tts_service.dart';
import '../tutor_state.dart';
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
  String _selectedLanguage = ''; // No default - user must select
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
    // await _ttsService.speak(_selectedLanguage == 'sa' ? 'नमस्ते! भवती भाषां/भाषां चिनोतु' :'नमस्ते! अपनी भाषा चुनें।');
  }

  void _selectLanguage(String languageCode) {
    setState(() {
      _selectedLanguage = languageCode;
      // Show encouraging message without speaking yet
      if (languageCode == 'hi') {
        _tutorMessage = 'बहुत अच्छा!';
      } else {
        _tutorMessage = 'उत्तमम्!';
      }
    });
  }

  Future<void> _confirmLanguageAndProceed() async {
    // Speak greeting in selected language
    String greeting;
    String ttsLang;
    if (_selectedLanguage == 'hi') {
      greeting = 'बहुत अच्छा! आओ सीखना शुरू करें।';
      ttsLang = 'hi-IN';
    } else {
      greeting = 'उत्तमम्! आगच्छतु, शिक्षामः।';
      ttsLang = 'hi-IN'; // Sanskrit uses Hindi TTS
    }

    setState(() => _tutorState = TutorState.thinking);

    await _ttsService.initialize(
      language: ttsLang,
      speechRate: 0.35,
      pitch: 1.0,
      volume: 1.0,
    );

    await _ttsService.speak(greeting);
    await _languageService.changeLanguage(_selectedLanguage);

    // Wait for locale to update in MaterialApp before navigating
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
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppDesign.backgroundGradient,
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // App icon/logo placeholder
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppDesign.primaryPurple.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppDesign.primaryPurple,
                          width: 4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                AppDesign.primaryPurple.withValues(alpha: 0.3),
                            blurRadius: 30,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_stories,
                        size: 60,
                        color: AppDesign.primaryPurple,
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Title
                    const Text(
                      'अपनी भाषा चुनें',
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Choose Your Language • भवतः भाषां चिनोतु',
                      style: TextStyle(
                        fontSize: 16,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                    ),

                    const SizedBox(height: 48),

                    _buildLanguageCard(
                      languageCode: 'sa',
                      title: 'संस्कृतम् (Sanskrit)',
                      subtitle: 'पठनं शिक्षितुं आरभत',
                      flag: 'ॐ',
                    ),
                    const SizedBox(height: 20),

                    _buildLanguageCard(
                      languageCode: 'hi',
                      title: 'हिंदी (Hindi)',
                      subtitle: 'पढ़ना सीखना शुरू करें',
                      flag: 'क',
                    ),

                    const SizedBox(height: 32),

                    // Continue button - shown only when language is selected
                  ],
                ),
              ),

              Positioned(
                bottom: 30,
                left: 24,
                child: ElevatedButton(
                  onPressed: _selectedLanguage.isNotEmpty
                      ? _confirmLanguageAndProceed
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppDesign.primaryPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 40,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 8,
                    shadowColor: AppDesign.primaryPurple.withValues(alpha: 0.4),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _selectedLanguage == 'hi'
                            ? 'आगे बढ़ें'
                            : _selectedLanguage == 'sa'
                                ? 'अग्रे गच्छतु'
                                : 'Continue',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        size: 28,
                      ),
                    ],
                  ),
                ),
              ),

              // Tutor at bottom right
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: () {
                    // Replay greeting
                    _greetUser();
                  },
                  child: SizedBox(
                    width: 180,
                    height: 180,
                    child: Stack(
                      children: [
                        // Tutor animation
                        Lottie.asset(
                          _tutorState == TutorState.thinking
                              ? 'assets/animations/tutor/speaking.lottie'
                              : 'assets/animations/tutor/idle.lottie',
                          width: 180,
                          height: 180,
                          fit: BoxFit.contain,
                          decoder: customDecoder,
                        ),
                        // Speech bubble
                        if (_tutorMessage.isNotEmpty)
                          Positioned(
                            top: 10,
                            right: 10,
                            child: Container(
                              constraints: const BoxConstraints(maxWidth: 120),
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
                                  fontSize: 14,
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
      ),
    );
  }

  Widget _buildLanguageCard({
    required String languageCode,
    required String title,
    required String subtitle,
    required String flag,
  }) {
    final isSelected = _selectedLanguage == languageCode;

    return GestureDetector(
      onTap: () => _selectLanguage(languageCode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF3E8FF) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color:
                isSelected ? AppDesign.primaryPurple : AppDesign.border,
            width: isSelected ? 3 : 2,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? AppDesign.primaryPurple.withValues(alpha: 0.2)
                  : Colors.black.withValues(alpha: 0.05),
              blurRadius: isSelected ? 20 : 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Flag/Icon
            Container(
              width: 50,
              height: 50,
              padding: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : const Color(0xFFF8FAFC),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  flag,
                  style: TextStyle(
                    fontSize: 32,
                    color:
                        isSelected ? AppDesign.primaryPurple : Colors.black87,
                  ),
                ),
              ),
            ),

            const SizedBox(width: 20),

            // Text
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isSelected
                          ? AppDesign.primaryPurple
                          : AppDesign.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),

            // Check icon
            if (isSelected)
              const Icon(
                Icons.check_circle,
                color: AppDesign.primaryPurple,
                size: 30,
              ),
          ],
        ),
      ),
    );
  }
}
