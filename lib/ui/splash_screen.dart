import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:read_story/util/extension.dart';

import '../design_system.dart';
import '../services/auth_service.dart';
import '../services/preferences_service.dart';
import '../services/tts_service.dart';
import '../services/user_stats_service.dart';
import 'home_screen.dart';
import 'language_selection_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.8, curve: Curves.elasticOut),
      ),
    );

    _animationController.forward();
    _initializeApp();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _initializeApp() async {
    // Initialize TTS in the background while showing splash screen
    final ttsInitFuture = _initializeTts();

    // Wait for minimum splash screen duration
    await Future.delayed(const Duration(seconds: 3));

    // Ensure TTS is initialized before proceeding
    await ttsInitFuture;

    if (!mounted) return;

    // Check if user is logged in
    final authService = AuthService();
    if (!authService.isLoggedIn) {
      // Not logged in, go to login screen
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
      );
      return;
    }

    // User is logged in, sync stats from Firestore
    final userStatsService = UserStatsService();
    await userStatsService.syncStatsFromFirestore();

    if (!mounted) return;

    // Check if tutorial has been completed
    final prefsService = PreferencesService();
    final tutorialCompleted = await prefsService.isTutorialCompleted();

    if (!mounted) return;

    // If tutorial not completed, show language selection first
    if (!tutorialCompleted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const LanguageSelectionScreen(),
        ),
      );
      return;
    }

    // Navigate to home screen if tutorial is completed
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => const HomeScreen(),
      ),
    );
  }

  Future<void> _initializeTts() async {
    try {
      print('🎙️ Initializing TTS service...');
      final ttsService = TtsService();
      await ttsService.initialize(
        language: 'hi-IN',
        speechRate: 0.35,
        pitch: 1.0,
        volume: 1.0,
      );
      print('✅ TTS service ready!');
    } catch (e) {
      print('⚠️ TTS initialization failed: $e');
      // Continue anyway - TTS will initialize later if needed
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppDesign.backgroundGradient,
        ),
        child: Center(
          child: AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              return FadeTransition(
                opacity: _fadeAnimation,
                child: Transform.scale(
                  scale: _scaleAnimation.value,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Animated logo container
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              AppDesign.primaryPurple.withValues(alpha: 0.1),
                              AppDesign.primaryGreen.withValues(alpha: 0.1),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppDesign.primaryPurple
                                  .withValues(alpha: 0.2),
                              blurRadius: 40,
                              spreadRadius: 10,
                            ),
                          ],
                        ),
                        child: Lottie.asset(
                          'assets/animations/tutor/speaking.lottie',
                          width: 200,
                          height: 200,
                          fit: BoxFit.contain,
                          decoder: customDecoder,
                        ),
                      ),
                      const SizedBox(height: 50),

                      // App Name with gradient
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            AppDesign.primaryPurple,
                            Color(0xFF6366F1),
                          ],
                        ).createShader(bounds),
                        child: const Text(
                          'Read Story',
                          style: TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 1.5,
                            height: 1.2,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Subtitle with gradient
                      ShaderMask(
                        shaderCallback: (bounds) => const LinearGradient(
                          colors: [
                            AppDesign.primaryGreen,
                            Color(0xFF059669),
                          ],
                        ).createShader(bounds),
                        child: const Text(
                          'Sanskrit & Hindi',
                          style: TextStyle(
                            fontSize: 20,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Tagline
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppDesign.primaryPurple.withValues(alpha: 0.15),
                              AppDesign.primaryGreen.withValues(alpha: 0.15),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(
                            color:
                                AppDesign.primaryPurple.withValues(alpha: 0.2),
                            width: 1.5,
                          ),
                        ),
                        child: const Text(
                          'Learn to read with AI',
                          style: TextStyle(
                            fontSize: 15,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),

                      // Loading indicator
                      SizedBox(
                        width: 60,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 1500),
                          builder: (context, value, child) {
                            return LinearProgressIndicator(
                              value: value,
                              backgroundColor: AppDesign.primaryPurple
                                  .withValues(alpha: 0.2),
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppDesign.primaryPurple,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              minHeight: 4,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
