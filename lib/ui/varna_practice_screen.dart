import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:read_story/services/word_sound_scorer.dart';
import 'package:read_story/read_along_channel.dart';
import 'package:read_story/tutor_state.dart';

import '../design_system.dart';
import '../services/tts_service.dart';
import '../widgets/corner_blob.dart';
import '../widgets/reading_tutor.dart';

class VarnaPracticeScreen extends StatefulWidget {
  const VarnaPracticeScreen({super.key});

  @override
  State<VarnaPracticeScreen> createState() => _VarnaPracticeScreenState();
}

class _VarnaPracticeScreenState extends State<VarnaPracticeScreen>
    with WidgetsBindingObserver {
  final TtsService _ttsService = TtsService();

  // Simple list of Varnas (mix of vowels and consonants for now)
  final List<String> _varnas = [
    'अ',
    'आ',
    'इ',
    'ई',
    'उ',
    'ऊ',
    'ऋ',
    'ए',
    'ऐ',
    'ओ',
    'औ',
    'अं',
    'अः',
    'क',
    'ख',
    'ग',
    'घ',
    'ङ',
    'च',
    'छ',
    'ज',
    'झ',
    'ञ',
    'ट',
    'ठ',
    'ड',
    'ढ',
    'ण',
    'त',
    'थ',
    'द',
    'ध',
    'न',
    'प',
    'फ',
    'ब',
    'भ',
    'म',
    'य',
    'र',
    'ल',
    'व',
    'श',
    'ष',
    'स',
    'ह',
    'क्ष',
    'त्र'
  ];

  int _currentIndex = 0;
  bool _isPlaying = false; // Used to prevent overlapping TTS calls

  // ASR State
  bool _isListening = false;
  bool _isDisposed = false;
  TutorState _tutorState = TutorState.idle;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Start listening automatically when screen opens
    _startListening();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _stopListening();
      _ttsService.stop();
    } else if (state == AppLifecycleState.resumed) {
      _startListening();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _isListening = false;
    WidgetsBinding.instance.removeObserver(this);

    _sub?.cancel();
    _ttsService.stop();

    // Fire and forget stop command
    ReadAlongChannel.stop();

    super.dispose();
  }

  Future<void> _startListening() async {
    if (_isListening || _isDisposed) return;

    // Check permission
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
      print("Error starting ASR: $e");
    }

    if (_isDisposed || !mounted) {
      ReadAlongChannel.stop();
      return;
    }

    // Set target words to FULL list of varnas
    _updateTargetList();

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

  /// Updates the full list of targets in the native ASR
  /// Should be called on init and after shuffle
  void _updateTargetList() {
    if (!_isListening || _isDisposed) return;

    ReadAlongChannel.setTargetWords(
      _varnas,
      language: 'hindi',
    );
    _updateCurrentIndexInAsr();
  }

  /// Updates just the current index in native ASR
  /// Fast and silent (no beep)
  void _updateCurrentIndexInAsr() {
    if (!_isListening || _isDisposed) return;
    ReadAlongChannel.setCurrentWordIndex(_currentIndex);
    ReadAlongChannel.clearBuffer();
  }

  void _processASREvent(Map<String, dynamic> event) {
    if (!_isListening) return;

    // Ignore ASR results while TTS is speaking to prevent self-triggering
    if (_isPlaying) return;

    // Ignore events if we are already in success state
    if (_tutorState == TutorState.correct) return;

    final scoresList = (event['scores'] as List<dynamic>?)
        ?.map((e) => (e as num).toDouble())
        .toList();

    if (scoresList != null && _currentIndex < scoresList.length) {
      final score = scoresList[_currentIndex]; // Check score for CURRENT word
      if (score >= WordSoundScorer.passMark) {
        _onCorrect();
      }
    }
  }

  Future<void> _onCorrect() async {
    // DO NOT STOP LISTENING - this prevents the beep

    setState(() {
      _tutorState = TutorState.correct;
    });

    // Wait for animation
    await Future.delayed(const Duration(milliseconds: 1500));

    if (mounted) {
      _next();
    }
  }

  void _next() {
    setState(() {
      if (_currentIndex < _varnas.length - 1) {
        _currentIndex++;
      } else {
        _currentIndex = 0;
      }
      _tutorState = TutorState.listening;
    });
    // Just update the index, don't restart mic
    _updateCurrentIndexInAsr();
  }

  void _previous() {
    setState(() {
      if (_currentIndex > 0) {
        _currentIndex--;
      } else {
        _currentIndex = _varnas.length - 1;
      }
      _tutorState = TutorState.listening;
    });
    // Just update the index, don't restart mic
    _updateCurrentIndexInAsr();
  }

  void _shuffle() {
    setState(() {
      _varnas.shuffle();
      _currentIndex = 0;
      _tutorState = TutorState.listening;
    });
    // Must update full list after shuffle
    _updateTargetList();
  }

  // Speak the current character manually (if needed) or for feedback
  Future<void> _speak() async {
    final varna = _varnas[_currentIndex];

    // DO NOT stop listening, just flag that we are playing
    // This prevents the beep/restart
    setState(() {
      _isPlaying = true;
      // Keep 'listening' animation if we were listening, or move to speaking
      if (_tutorState == TutorState.listening ||
          _tutorState == TutorState.idle) {
        _tutorState = TutorState.thinking;
      }
    });

    try {
      await _ttsService.setLanguage('hi-IN');
      await _ttsService.speak(varna);
    } finally {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          // Restore state
          if (_isListening) {
            _tutorState = TutorState.listening;
          } else {
            _tutorState = TutorState.idle;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Use dynamic color based on varna index for background
    final color = [
      AppDesign.primaryPurple,
      AppDesign.primaryGreen,
      AppDesign.accentOrange,
      AppDesign.accentRed,
      AppDesign.accentYellow,
    ][_currentIndex % 5];

    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: color,
        // Optional: reduce floating circle opacity for cleaner look
        floatingCircles: [
          ScreenFloatingCircle(
              top: 100, left: -20, size: 80, opacity: 0.1, color: color),
          ScreenFloatingCircle(
              bottom: 150, right: -30, size: 60, opacity: 0.1, color: color),
        ],
        child: SafeArea(
          child: Column(
            children: [
              // Custom Header requiring no AppBar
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
                      'Varna Practice',
                      style: TextStyle(
                        color: AppDesign.textPrimary,
                        fontWeight: FontWeight.bold,
                        fontSize: 20,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.shuffle_rounded,
                          color: AppDesign.textPrimary),
                      onPressed: _shuffle,
                      tooltip: 'Shuffle',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: Column(
                  children: [
                    const Spacer(),
                    // Main Character Card
                    Center(
                      child: InkWell(
                        onTap: _speak, // Tap card to hear pronunciation
                        borderRadius: BorderRadius.circular(40),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 280,
                          height: 320,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: AppDesign.cardGradient(),
                            borderRadius: BorderRadius.circular(40),
                            border: Border.all(
                              color: color.withValues(alpha: 0.3),
                              width: 2,
                            ),
                            boxShadow: AppDesign.mediumShadow(color),
                          ),
                          child: Text(
                            _varnas[_currentIndex],
                            style: TextStyle(
                              fontSize: 140,
                              fontWeight: FontWeight.bold,
                              color: color,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),

                    // Reading Tutor
                    ReadingTutor(
                      state: _tutorState,
                      onTap: _speak,
                    ),

                    const SizedBox(height: 20),

                    // Navigation Controls
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: _previous,
                          icon: const Icon(Icons.arrow_back_ios_rounded),
                          color: AppDesign.textSecondary,
                          iconSize: 32,
                          padding: const EdgeInsets.all(16),
                        ),
                        const SizedBox(width: 40),
                        IconButton(
                          onPressed: _next,
                          icon: const Icon(Icons.arrow_forward_ios_rounded),
                          color: AppDesign.textSecondary,
                          iconSize: 32,
                          padding: const EdgeInsets.all(16),
                        ),
                      ],
                    ),

                    const Spacer(flex: 2),
                    const Text(
                      'Speak the character clearly',
                      style: AppDesign.caption,
                    ),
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
}
