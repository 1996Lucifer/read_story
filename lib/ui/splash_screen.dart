import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:read_story/util/extension.dart';

import '../design_system.dart';
import '../services/app_version_service.dart';
import '../services/auth_service.dart';
import '../services/connectivity_service.dart';
import '../services/preferences_service.dart';
import '../services/game_words_service.dart';
import '../services/story_service.dart';
import '../services/tts_service.dart';
import '../services/user_stats_service.dart';
import '../widgets/app_version_popup.dart';
import '../widgets/corner_blob.dart';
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
    // Initialize connectivity service first
    final connectivityService = ConnectivityService();
    await connectivityService.init();

    // Initialize TTS and preload stories in parallel while showing splash screen
    final ttsInitFuture = _initializeTts();
    final storyPreloadFuture = StoryService.preloadStories();

    // Wait for minimum splash screen duration
    await Future.delayed(const Duration(seconds: 3));

    // Ensure TTS and stories are loaded before proceeding
    // Note: StoryService.preloadStories fetches Remote Config, so we must wait for it
    // before initializing services that depend on Remote Config (like GameWordsService)
    await Future.wait([ttsInitFuture, storyPreloadFuture]);

    // Now safe to fetch dependent config
    await GameWordsService().getVarnaWords();

    if (!mounted) return;

    // Version check (Remote Config already fetched by StoryService)
    final versionInfo = await AppVersionService.check();
    if (!mounted) return;
    if (versionInfo.forceUpdate) {
      await AppVersionPopup.show(context, info: versionInfo);
      return;
    }
    if (versionInfo.optionalUpdate) {
      AppVersionService.pendingOptionalUpdateInfo = versionInfo;
    }

    // Check if user is logged in
    if (!mounted) return;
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

    // User is logged in - smart sync (only if online and not synced recently)
    // This minimizes Firebase reads to save costs
    final userStatsService = UserStatsService();

    if (connectivityService.isOnline) {
      // Ensure user document exists (fixes issues if initial creation failed)
      print('🔄 Ensuring user initialization...');
      await userStatsService.initializeUser();

      // Sync pending local changes to Firebase first
      await userStatsService.syncPendingToFirestore();
      // Then do a smart sync from Firebase (only if 24h+ since last sync)
      await userStatsService.smartSyncFromFirestore();
    } else {
      print('Offline mode - using local data');
    }

    if (!mounted) return;

    // Check if tutorial has been completed (always from local storage)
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
      print('Initializing TTS service...');
      final ttsService = TtsService();
      await ttsService.initialize(
        language: 'hi-IN',
        speechRate: 0.35,
        pitch: 1.0,
        volume: 1.0,
      );
      print('TTS service ready!');
    } catch (e) {
      print('TTS initialization failed: $e');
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
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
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
                      // Animated tutor with decorative background
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          // Outer glow circle
                          Container(
                            width: 280,
                            height: 280,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  AppDesign.primaryPurple
                                      .withValues(alpha: 0.15),
                                  AppDesign.primaryPurple
                                      .withValues(alpha: 0.05),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                          // Inner decorative circle
                          Container(
                            width: 240,
                            height: 240,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppDesign.primaryPurple
                                    .withValues(alpha: 0.2),
                                width: 2,
                              ),
                            ),
                          ),
                          // Tutor animation
                          Lottie.asset(
                            'assets/animations/tutor/speaking.lottie',
                            width: 200,
                            height: 200,
                            fit: BoxFit.contain,
                            decoder: customDecoder,
                          ),
                        ],
                      ),
                      const SizedBox(height: 50),

                      // App Name with green accent
                      RichText(
                        textAlign: TextAlign.center,
                        text: const TextSpan(
                          style: TextStyle(
                            fontSize: 42,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            height: 1.2,
                          ),
                          children: [
                            TextSpan(
                              text: 'Read ',
                              style: TextStyle(color: AppDesign.textPrimary),
                            ),
                            TextSpan(
                              text: 'Story',
                              style: TextStyle(color: AppDesign.primaryPurple),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Subtitle
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppDesign.primaryPurple.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(25),
                          border: Border.all(
                            color:
                                AppDesign.primaryPurple.withValues(alpha: 0.2),
                            width: 1.5,
                          ),
                        ),
                        child: const Text(
                          'Sanskrit & Hindi',
                          style: TextStyle(
                            fontSize: 16,
                            color: AppDesign.primaryPurple,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Tagline
                      const Text(
                        'Learn to read with AI',
                        style: TextStyle(
                          fontSize: 15,
                          color: AppDesign.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 50),

                      // Loading indicator
                      SizedBox(
                        width: 60,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 2500),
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
