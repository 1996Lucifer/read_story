import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:read_story/util/extension.dart';

import '../design_system.dart';
import '../services/auth_service.dart';
import '../services/preferences_service.dart';
import '../services/user_stats_service.dart';
import '../widgets/corner_blob.dart';
import 'home_screen.dart';
import 'language_selection_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final UserStatsService _userStatsService = UserStatsService();
  final PreferencesService _prefsService = PreferencesService();

  bool _isLoading = false;
  String? _errorMessage;

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOut),
      ),
    );

    _slideAnimation = Tween<double>(begin: 50.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 0.8, curve: Curves.easeOut),
      ),
    );

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userCredential = await _authService.signInWithGoogle();

      if (userCredential == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      await _handleSuccessfulLogin();
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Sign in failed. Please try again.';
      });
      print('Sign in error: $e');
    }
  }

  Future<void> _signInWithApple() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final userCredential = await _authService.signInWithApple();

      if (userCredential == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      await _handleSuccessfulLogin();
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Apple Sign in failed. Please try again.';
      });
      print('Apple Sign in error: $e');
    }
  }

  Future<void> _handleSuccessfulLogin() async {
    // Initialize user in Firestore
    await _userStatsService.initializeUser();

    // Sync stats from Firestore
    await _userStatsService.syncStatsFromFirestore();

    if (!mounted) return;

    // Check if tutorial has been completed
    final tutorialCompleted = await _prefsService.isTutorialCompleted();

    if (!mounted) return;

    // Navigate to appropriate screen
    if (!tutorialCompleted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const LanguageSelectionScreen(),
        ),
      );
    } else {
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
        floatingCircles: const [
          ScreenFloatingCircle(top: 120, left: -20, size: 50, opacity: 0.12),
        ],
        child: SafeArea(
          child: AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              return FadeTransition(
                opacity: _fadeAnimation,
                child: Transform.translate(
                  offset: Offset(0, _slideAnimation.value),
                  child: child,
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // Tutor animation with decorative background
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      // Decorative circles
                      Positioned(
                        top: 20,
                        left: 20,
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color:
                                AppDesign.primaryPurple.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 30,
                        right: 10,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color:
                                AppDesign.primaryPurple.withValues(alpha: 0.2),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      // Main tutor animation
                      Container(
                        padding: const EdgeInsets.all(20),
                        child: Lottie.asset(
                          'assets/animations/tutor/speaking.lottie',
                          width: 200,
                          height: 200,
                          fit: BoxFit.contain,
                          decoder: customDecoder,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 40),

                  // Main text with highlighted word
                  RichText(
                    textAlign: TextAlign.center,
                    text: const TextSpan(
                      style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        color: AppDesign.textPrimary,
                        height: 1.2,
                      ),
                      children: [
                        TextSpan(text: "Let's read a "),
                        TextSpan(
                          text: "story",
                          style: TextStyle(
                            color: AppDesign.primaryPurple,
                          ),
                        ),
                        TextSpan(text: "\nfrom you"),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Subtitle
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'Learn Sanskrit & Hindi by reading stories with your AI companion.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        color: AppDesign.textSecondary,
                        height: 1.5,
                      ),
                    ),
                  ),

                  const Spacer(flex: 2),

                  // Error message
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppDesign.accentRed.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppDesign.accentRed.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: AppDesign.accentRed,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: const TextStyle(
                                color: AppDesign.accentRed,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],

                  // Login button - Green style matching the design
                  _buildLoginButton(),

                  if (!kIsWeb && Platform.isIOS) ...[
                    const SizedBox(height: 16),
                    _buildAppleLoginButton(),
                  ],

                  const SizedBox(height: 20),

                  // Terms text
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'By signing in, you agree to our Terms of Service and Privacy Policy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppDesign.textTertiary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _signInWithGoogle,
      child: _buildButtonContainer(
        color: AppDesign.primaryPurple,
        icon: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(4),
          ),
          padding: const EdgeInsets.all(4),
          child: Image.network(
            'https://www.google.com/favicon.ico',
            width: 16,
            height: 16,
            errorBuilder: (context, error, stackTrace) {
              return const Text(
                'G',
                style: TextStyle(
                  color: AppDesign.primaryPurple,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        text: 'Continue with Google',
        textColor: Colors.white,
      ),
    );
  }

  Widget _buildAppleLoginButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _signInWithApple,
      child: _buildButtonContainer(
        color: Colors.black,
        icon: const Icon(
          Icons.apple,
          color: Colors.white,
          size: 28,
        ),
        text: 'Continue with Apple',
        textColor: Colors.white,
      ),
    );
  }

  Widget _buildButtonContainer({
    required Color color,
    required Widget icon,
    required String text,
    required Color textColor,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: _isLoading
          ? const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                icon,
                const SizedBox(width: 12),
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ],
            ),
    );
  }
}
