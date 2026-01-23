import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:read_story/read_along_channel.dart';
import 'package:read_story/tutor_state.dart';
import 'package:read_story/util/extension.dart';

import '../design_system.dart';
import '../models/reading_mode.dart';
import '../models/story.dart';
import '../services/tts_service.dart';
import '../services/tutor_message_service.dart';
import '../services/user_stats_service.dart';
import '../util/event_throttler.dart';
import '../widgets/corner_blob.dart';
import '../widgets/mic_indicator.dart';
import '../widgets/reading_tutor.dart';
import '../widgets/word_grid.dart';

class ReadAlongScreen extends StatefulWidget {
  final Story story;
  final ReadingMode readingMode;
  const ReadAlongScreen({
    super.key,
    required this.story,
    this.readingMode = ReadingMode.sentence,
  });

  @override
  State<ReadAlongScreen> createState() => _ReadAlongScreenState();
}

class _ReadAlongScreenState extends State<ReadAlongScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // ================= SERVICES =================
  final TtsService _ttsService = TtsService();

  // ================= STATE =================
  bool _isListening = false;
  bool _sentenceAdvancing = false;
  bool _isTtsSpeaking = false;
  bool _isLoading = true; // Show loading indicator initially

  double _mic = 0.0;

  int _currentWordIndex = 0;

  List<String> _words = [];
  List<String> _displayItems = []; // Includes words and punctuation for display
  List<int?> _displayToWordIndex =
      []; // Maps display index to word index (null for punctuation)
  final Map<int, double> _scores = {};
  final Map<int, int> _attempts = {}; // Track attempts per word

  StreamSubscription? _sub;
  Timer? _autoSpeakTimer;
  EventThrottler<Map<String, dynamic>>? _eventThrottler;

  // ================= VAD =================
  bool _voiceActive = false;
  Timer? _vadSilenceTimer;
  static const double _vadThreshold =
      0.004; // Very sensitive for first-attempt recognition
  static const Duration _vadSilenceDelay = Duration(milliseconds: 800);

  // ================= AUTO REPEAT =================
  int _repeatCount = 0;
  static const int _maxRepeats =
      3; // Allow 2 tutor interventions per word (2 × 5 second timeouts)
  static const int _maxAttemptsPerWord = 3;

  // ================= UI =================
  late AnimationController _pulseController;
  late LinearGradient _bg;

  // ================= TUTOR =================
  TutorState _tutorState = TutorState.idle;
  String _tutorMessage = '';
  Timer? _messageTimer;
  int _consecutiveCorrect = 0;

  // ================= STATS =================
  DateTime? _startTime;
  bool _isPracticeMode = false; // Track if we're in practice mode
  Timer? _progressUpdateTimer; // Throttle progress updates

  /// Update reading progress (throttled to minimize Firebase writes)
  void _updateReadingProgress() {
    // Cancel existing timer
    _progressUpdateTimer?.cancel();

    // Schedule update after 3 seconds of inactivity (batch updates)
    _progressUpdateTimer = Timer(const Duration(seconds: 3), () async {
      final statsService = UserStatsService();
      final language = widget.story.language == StoryLanguage.sanskrit
          ? 'sanskrit'
          : 'hindi';
      await statsService.trackStoryReading(
        storyId: widget.story.id,
        language: language,
        wordPosition: _currentWordIndex,
        isCompleted: false,
        wordScores: Map<int, double>.from(_scores),
      );
    });
  }

  // ================= INIT =================
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // Add lifecycle observer
    _setupTheme();
    _setupPulse();

    // Load UI immediately, TTS in parallel (non-blocking)
    Future.microtask(() async {
      // Start both operations in parallel - UI loads while TTS initializes
      final ttsSetup = _setupTts();
      final sentenceLoad = _loadSentence();

      // Wait for both to complete
      await Future.wait([ttsSetup, sentenceLoad]);

      // Hide loading indicator and show content
      setState(() {
        _isLoading = false;
      });

      // Now speak the greeting (both TTS and UI are ready)
      await _speakGreeting();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // Stop TTS and listening when app goes to background
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _ttsService.stop(); // Stop TTS immediately
      _autoSpeakTimer?.cancel(); // Cancel any pending auto-speak timers
      _messageTimer?.cancel(); // Cancel message timers
      if (_isListening) {
        ReadAlongChannel.stop(); // Stop listening
      }
    }
    // Resume is handled automatically by native side
    // Native onResume() will restart recording if it was active
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this); // Remove lifecycle observer
    _sub?.cancel();
    _autoSpeakTimer?.cancel();
    _vadSilenceTimer?.cancel();
    _messageTimer?.cancel();
    _progressUpdateTimer?.cancel();
    _eventThrottler?.dispose();
    ReadAlongChannel.stop();
    _pulseController.dispose();

    // Final progress update before disposing
    _progressUpdateTimer?.cancel();
    final statsService = UserStatsService();
    final language =
        widget.story.language == StoryLanguage.sanskrit ? 'sanskrit' : 'hindi';
    statsService.trackStoryReading(
      storyId: widget.story.id,
      language: language,
      wordPosition: _currentWordIndex,
      isCompleted: false,
      wordScores: Map<int, double>.from(_scores),
    );

    // Stop TTS immediately
    _ttsService.stop();

    super.dispose();
  }

  // ================= SETUP =================
  void _setupTheme() {
    // Clean white background matching new design
    _bg = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white,
        Color(0xFFF8FAFC), // Slate 50
      ],
    );
  }

  void _setupPulse() {
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  Future<void> _setupTts() async {
    // Initialize TTS service with callbacks to update UI state
    await _ttsService.initialize(
      language: 'hi-IN', // Can be changed based on story language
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
          });
        }
      },
      onError: (msg) {
        if (mounted) {
          setState(() {
            _isTtsSpeaking = false;
          });
        }
      },
    );
  }

  /// Speak text and wait for it to finish
  Future<void> _speakAndWait(String text) async {
    await _ttsService.speak(text);
  }

  // ================= LOAD SENTENCE =================
  Future<void> _loadSentence() async {
    // Build words list (for tracking) and display list (for UI)
    // This is FAST and shows UI immediately
    _words = [];
    _displayItems = [];
    _displayToWordIndex = [];

    for (int i = 0; i < widget.story.sentences.length; i++) {
      final sentence = widget.story.sentences[i];
      final sentenceWords =
          sentence.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();

      // Add words to tracking list and display list
      for (final word in sentenceWords) {
        final wordIndex = _words.length;
        _words.add(word);
        _displayItems.add(word);
        _displayToWordIndex.add(wordIndex);
      }

      // Add poorn viram after each sentence (including the last)
      _displayItems.add('।');
      _displayToWordIndex
          .add(null); // null means it's punctuation, not a tracked word
    }

    _scores.clear();
    _attempts.clear();
    _repeatCount = 0;
    _consecutiveCorrect = 0;

    // Load reading progress if available
    final statsService = UserStatsService();
    final progress = await statsService.getStoryProgress(widget.story.id);
    if (progress != null && progress['wordPosition'] != null) {
      final savedPosition = progress['wordPosition'] as int;
      // Resume from saved position (but don't exceed word count)
      _currentWordIndex = savedPosition < _words.length ? savedPosition : 0;

      // Restore word scores if available (for green/red word markers)
      if (progress['wordScores'] != null) {
        final savedScores = progress['wordScores'] as Map<String, dynamic>;
        for (final entry in savedScores.entries) {
          final wordIndex = int.tryParse(entry.key);
          if (wordIndex != null && wordIndex < _words.length) {
            _scores[wordIndex] = (entry.value as num).toDouble();
          }
        }
      }
    } else {
      _currentWordIndex = 0;
    }

    // Track story reading start
    final language =
        widget.story.language == StoryLanguage.sanskrit ? 'sanskrit' : 'hindi';
    await statsService.trackStoryReading(
      storyId: widget.story.id,
      language: language,
      wordPosition: _currentWordIndex,
      isCompleted: false,
      wordScores: _scores.isNotEmpty ? Map<int, double>.from(_scores) : null,
    );
    _sentenceAdvancing = false; // Reset completion dialog guard
    _isPracticeMode = false; // Reset practice mode flag
    _startTime = DateTime.now(); // Start tracking time

    // Send target words to native side and clear buffer for fresh start
    ReadAlongChannel.setTargetWords(
      _words,
      language:
          widget.story.language == StoryLanguage.hindi ? 'hindi' : 'sanskrit',
    );
    ReadAlongChannel
        .clearBuffer(); // Clear accumulated text from previous attempt

    // IMPORTANT: Tell native side which word we're starting from
    // This is critical when resuming an unfinished story - without this,
    // the native side thinks we're on word 0 and won't recognize the first word
    if (_currentWordIndex > 0) {
      ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);
    }

    // Update tutor state with greeting message
    // This shows the UI with the greeting text immediately
    setState(() {
      _tutorState = TutorState.idle;
      _tutorMessage =
          TutorMessageService.getStartMessage(widget.story.language);
    });
  }

  // Speak greeting after TTS is ready (called separately)
  Future<void> _speakGreeting() async {
    await _speakAndWait(_tutorMessage);

    // Safely resume listening after TTS completes
    await _safeResumeListening();
  }

  // ================= WORD ADVANCEMENT =================
  bool _sentenceDone() {
    // In practice mode, ONLY words with score >= 0.7 are considered done
    // In normal mode, words can be done if recognized OR failed after max attempts
    if (_isPracticeMode) {
      // PRACTICE MODE: Strict - all words must be correctly recognized
      for (int i = 0; i < _words.length; i++) {
        final score = _scores[i] ?? 0.0;
        if (score < 0.7) return false;
      }
      return true;
    }

    // NORMAL MODE: Check if all words have been completed (either recognized >= 0.7 or failed after max attempts)

    // A word is "done" if it's properly recognized (>= 0.7)
    // OR if it failed after max attempts (score <= 0.35 AND attempts >= 3)
    // OR in sentence mode, if it has a partial score but was BEFORE current word (attempts == 0 AND index < current)
    for (int i = 0; i < _words.length; i++) {
      final score = _scores[i] ?? 0.0;
      final attempts = _attempts[i] ?? 0;

      // Word is recognized
      if (score >= 0.7) continue;

      // Word failed after max attempts (only happens in word mode or when it was current word)
      if (score <= 0.35 && attempts >= _maxAttemptsPerWord) continue;

      // In sentence mode: partial scores without attempts are acceptable ONLY for words BEFORE current index
      // (user may have said the word but not perfectly while reading other words in the past)
      // Words at or after current index with partial scores are NOT done yet
      if (widget.readingMode == ReadingMode.sentence &&
          attempts == 0 &&
          score > 0.0 &&
          i < _currentWordIndex) {
        continue;
      }

      // Word is not done
      return false;
    }
    return true;
  }

  // ================= VAD =================
  void _updateVad(double rms) {
    if (rms > _vadThreshold) {
      _voiceActive = true;
      _vadSilenceTimer?.cancel();
      _vadSilenceTimer = null;

      // Update to listening state when voice is detected
      if (_tutorState != TutorState.listening) {
        setState(() {
          _tutorState = TutorState.listening;
          _tutorMessage =
              TutorMessageService.getListeningMessage(widget.story.language);
        });
      }
    } else if (_voiceActive && _vadSilenceTimer == null) {
      _vadSilenceTimer = Timer(_vadSilenceDelay, () {
        setState(() {
          _voiceActive = false;
          // Return to idle when silence is detected
          if (_tutorState == TutorState.listening) {
            _tutorState = TutorState.idle;
            _tutorMessage = '';
          }
        });
      });
    }
  }

  // ================= AUTO SPEAK =================
  void _resetAutoSpeakTimer() {
    _autoSpeakTimer?.cancel();
    _autoSpeakTimer = Timer(const Duration(seconds: 8), () async {
      if (!_isListening) return;
      if (_currentWordIndex >= _words.length) return;

      // Only skip if word is completely recognized (score >= 0.7)
      if ((_scores[_currentWordIndex] ?? 0.0) >= 0.7) return;
      if (_repeatCount >= _maxRepeats) return;

      _repeatCount++;

      // Increment attempt count for current word
      final currentAttempts = (_attempts[_currentWordIndex] ?? 0) + 1;
      setState(() {
        _attempts[_currentWordIndex] = currentAttempts;
      });

      // Check if we've exceeded max attempts for this word
      // IMPORTANT: In practice mode, never skip words - keep practicing until correct
      if (currentAttempts >= _maxAttemptsPerWord && !_isPracticeMode) {
        // Mark word as failed (score 0.3 means failed/red - needs practice)
        setState(() {
          _scores[_currentWordIndex] = 0.3;
        });

        // Stop listening before TTS
        await _stop();

        // Update tutor to show "let's move on" message
        setState(() {
          _tutorState = TutorState.thinking;
          _tutorMessage = widget.story.language == StoryLanguage.sanskrit
              ? "चलतु, अग्रिमं शब्दं कुर्वामः!" // "Come, let's do the next word!" in Sanskrit
              : "चलो, अगला शब्द करते हैं!"; // "Come, let's do the next word!" in Hindi
        });

        // Just speak the message (NOT the word itself)
        await _speakAndWait(_tutorMessage);

        // Move to next word
        _currentWordIndex++;
        _repeatCount = 0; // Reset repeat count for next word
        ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);

        // Check if we're done
        if (_currentWordIndex >= _words.length) {
          // All words attempted, check completion
          if (_sentenceDone()) {
            await _onSentenceDone();
          }
        } else {
          // Resume listening for next word - auto-speak will help after 5 seconds
          await _safeResumeListening();
        }
        return;
      }

      // Stop listening before TTS to prevent feedback loop
      await _stop();

      // Update tutor to thinking state (visual update)
      setState(() {
        _tutorState = TutorState.thinking;
        _tutorMessage = TutorMessageService.getStrugglingMessage(
            _repeatCount, widget.story.language);
      });

      // Speak the struggling message, then the word
      await _speakAndWait(_tutorMessage);
      await _speakAndWait(_words[_currentWordIndex]);

      // Safely resume listening after TTS completes
      await _safeResumeListening();
    });
  }

  // ================= ASR =================
  Future<void> _toggle() async => _isListening ? _stop() : _start();

  /// Request microphone permission
  /// Returns true if permission is granted, false otherwise
  Future<bool> _requestMicrophonePermission() async {
    final status = await Permission.microphone.status;

    if (status.isGranted) {
      return true;
    }

    if (status.isDenied) {
      // Request permission
      final result = await Permission.microphone.request();
      return result.isGranted;
    }

    if (status.isPermanentlyDenied) {
      // User has permanently denied permission, need to open settings
      print('⚠️ Microphone permission permanently denied, opening settings');
      await openAppSettings();
      return false;
    }

    return false;
  }

  /// Safely resumes listening after ensuring TTS has completely finished
  Future<void> _safeResumeListening() async {
    // Add a small buffer after TTS completes to ensure audio output has finished
    await Future.delayed(const Duration(milliseconds: 250));

    // Resume listening if still mounted and not already listening
    if (mounted && !_isListening && !_isTtsSpeaking) {
      await _start();
    }
  }

  Future<void> _start() async {
    // Don't start listening if TTS is currently speaking
    if (_isTtsSpeaking) {
      return;
    }

    // Request microphone permission before starting
    // This is done here (not at app start) to provide better UX
    final hasPermission = await _requestMicrophonePermission();
    if (!hasPermission) {
      if (mounted) {
        // Show error message to user
        setState(() {
          _tutorState = TutorState.idle;
          _tutorMessage = 'माइक्रोफ़ोन अनुमति आवश्यक है। सेटिंग्स में जाएं।';
        });
      }
      return;
    }

    setState(() {
      _isListening = true;
      // Start in idle state, will transition to listening when voice is detected
      _tutorState = TutorState.idle;
      _tutorMessage = '';
    });
    await ReadAlongChannel.start();
    _resetAutoSpeakTimer();

    // Initialize throttler to limit UI updates to ~60 FPS (16ms interval) for responsive feedback
    _eventThrottler = EventThrottler<Map<String, dynamic>>(
      interval: const Duration(milliseconds: 16),
      onThrottledEvent: _processEvent,
    );

    _sub = ReadAlongChannel.scores().listen((event) async {
      // Use throttler to reduce setState frequency
      _eventThrottler?.processEvent(event);
    });
  }

  // Process events with throttling to avoid excessive setState calls
  Future<void> _processEvent(Map<String, dynamic> event) async {
    final rms = (event['rms'] ?? 0.0).toDouble();
    final scoresList = (event['scores'] as List<dynamic>?)
        ?.map((e) => (e as num).toDouble())
        .toList();

    // Track if we advanced the word in this update (to prevent AUTO-SKIP from double-skipping)
    bool justAdvanced = false;

    if (widget.readingMode == ReadingMode.word) {
      // WORD MODE: Only update current word score (classic word-by-word mode)
      if (scoresList != null &&
          scoresList.isNotEmpty &&
          _currentWordIndex < scoresList.length) {
        final currentScore = scoresList[_currentWordIndex];
        final oldScore = _scores[_currentWordIndex] ?? 0.0;

        setState(() {
          _mic = rms;
          _scores[_currentWordIndex] = max(oldScore, currentScore);
        });

        // Check if current word just crossed 0.7 threshold
        if (oldScore < 0.7 && currentScore >= 0.7) {
          justAdvanced = true;
          _consecutiveCorrect++;

          final shouldSpeak =
              _consecutiveCorrect % 2 == 0 || _consecutiveCorrect == 1;

          if (shouldSpeak) {
            await _stop();
            setState(() {
              _tutorState = TutorState.correct;
              _tutorMessage = TutorMessageService.getWordCorrectMessage(
                  widget.story.language);
            });
            await Future.delayed(const Duration(milliseconds: 50));
            await _speakAndWait(_tutorMessage);

            setState(() {
              _currentWordIndex++;
              _repeatCount = 0;
            });
            ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);

            if (_currentWordIndex >= _words.length && _sentenceDone()) {
              await _onSentenceDone();
              return;
            }

            await _safeResumeListening();
            return;
          } else {
            setState(() {
              _tutorState = TutorState.correct;
              _tutorMessage = TutorMessageService.getWordCorrectMessage(
                  widget.story.language);
            });
            await Future.delayed(const Duration(milliseconds: 30));

            setState(() {
              _currentWordIndex++;
              _repeatCount = 0;
            });
            ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);
            _resetAutoSpeakTimer();

            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                setState(() {
                  _tutorState = TutorState.idle;
                  _tutorMessage = '';
                });
              }
            });

            if (_currentWordIndex >= _words.length && _sentenceDone()) {
              await _onSentenceDone();
              return;
            }
          }
        }
      } else {
        setState(() {
          _mic = rms;
        });
      }
    } else {
      // SENTENCE MODE: Update ALL word scores simultaneously (Google Read Story style)
      if (scoresList != null && scoresList.isNotEmpty) {
        // Store old scores before updating to detect which words were newly recognized
        final Map<int, double> oldScores = Map.from(_scores);

        setState(() {
          _mic = rms;
          // Update ALL word scores (not just current word)
          for (int i = 0; i < scoresList.length && i < _words.length; i++) {
            final oldScore = _scores[i] ?? 0.0;
            _scores[i] = max(oldScore, scoresList[i]);
          }
        });

        // Find which word was newly recognized (crossed 0.7 threshold)
        // Look for the LAST word that was newly recognized at or after current index
        int? lastNewlyRecognizedIndex;
        for (int i = _currentWordIndex;
            i < _words.length && i < scoresList.length;
            i++) {
          final oldScore = oldScores[i] ?? 0.0;
          final newScore = _scores[i] ?? 0.0;
          if (oldScore < 0.7 && newScore >= 0.7) {
            lastNewlyRecognizedIndex = i;
          }
        }

        // Check if any word was just recognized
        if (lastNewlyRecognizedIndex != null) {
          // IMPORTANT: Only advance if all words from current to newly recognized are complete
          // This prevents skipping over unrecognized words
          bool canAdvance = true;
          for (int i = _currentWordIndex; i <= lastNewlyRecognizedIndex; i++) {
            if ((_scores[i] ?? 0.0) < 0.7) {
              canAdvance = false;
              break;
            }
          }

          if (!canAdvance) {
            // There are gaps (unrecognized words) - don't advance
            // Just continue listening
            lastNewlyRecognizedIndex = null;
          }
        }

        // Check if any word was just recognized AND we can safely advance
        if (lastNewlyRecognizedIndex != null) {
          justAdvanced = true;
          _consecutiveCorrect++;

          // Speak celebration every 2-3 words to avoid too much interruption
          final shouldSpeak =
              _consecutiveCorrect % 2 == 0 || _consecutiveCorrect == 1;

          if (shouldSpeak) {
            // IMPORTANT: Stop listening immediately to prevent ASR from picking up TTS
            await _stop();

            // Update visual state immediately
            setState(() {
              _tutorState = TutorState.correct;
              _tutorMessage = TutorMessageService.getWordCorrectMessage(
                  widget.story.language);
            });

            // Brief moment to show green (just enough to see it)
            await Future.delayed(const Duration(milliseconds: 50));

            // Speak celebration
            await _speakAndWait(_tutorMessage);

            // Move to next word after the last recognized word
            setState(() {
              _currentWordIndex = lastNewlyRecognizedIndex! + 1;
              _repeatCount = 0; // Reset repeat count for next word
            });
            ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);

            // Check if we're done
            if (_currentWordIndex >= _words.length && _sentenceDone()) {
              await _onSentenceDone();
              return;
            }

            // Safely resume listening after TTS completes
            await _safeResumeListening();
            return; // Exit early to avoid processing more events during celebration
          } else {
            // Visual update only, no speech - move quickly to next word
            setState(() {
              _tutorState = TutorState.correct;
              _tutorMessage = TutorMessageService.getWordCorrectMessage(
                  widget.story.language);
            });

            // Very brief pause to show green color
            await Future.delayed(const Duration(milliseconds: 30));

            // Move to next word after the last recognized word
            setState(() {
              _currentWordIndex = lastNewlyRecognizedIndex! + 1;
              _repeatCount = 0; // Reset repeat count for next word
            });
            ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);
            _updateReadingProgress(); // Track progress

            // IMPORTANT: Reset auto-speak timer for the new word
            _resetAutoSpeakTimer();

            // Clear message after duration and return to idle
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                setState(() {
                  _tutorState = TutorState.idle;
                  _tutorMessage = '';
                });
              }
            });

            // Check if we're done
            if (_currentWordIndex >= _words.length && _sentenceDone()) {
              await _onSentenceDone();
              return;
            }
          }
        } // End of lastNewlyRecognizedIndex check
      } else {
        // Just update mic level if no scores to process in sentence mode
        setState(() {
          _mic = rms;
        });
      }
    } // End of sentence mode

    _updateVad(rms);

    // AUTO-SKIP: Only for sentence mode - ensure cursor is on next unmatched word
    // In word mode, strictly advance one word at a time
    if (widget.readingMode == ReadingMode.sentence) {
      // This runs at the end of every score update to catch any missed skips
      // BUT: Don't run if we just advanced in this same update (prevents double-skipping)
      if (!justAdvanced &&
          _currentWordIndex < _words.length &&
          (_scores[_currentWordIndex] ?? 0.0) >= 0.7) {
        // Find next unmatched word
        int nextUnmatched = _currentWordIndex;
        while (nextUnmatched < _words.length &&
            (_scores[nextUnmatched] ?? 0.0) >= 0.7) {
          nextUnmatched++;
        }

        // Skip ahead if we found a new unmatched word
        if (nextUnmatched != _currentWordIndex &&
            nextUnmatched < _words.length) {
          setState(() {
            _currentWordIndex = nextUnmatched;
            _repeatCount = 0; // Reset repeat count for new word
          });
          _updateReadingProgress(); // Track progress
          ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);
          _resetAutoSpeakTimer(); // Reset timer for the new word
        }
      }
    }

    // Check if sentence is complete
    if (_sentenceDone()) {
      _onSentenceDone();
    }

    // NOTE: Do NOT reset auto-speak timer on voice activity
    // Timer should run for 5 seconds total, not 5 seconds of silence
    // This allows TTS to interfere if user struggles for 5 seconds
  }

  Future<void> _stop() async {
    _autoSpeakTimer?.cancel();
    _vadSilenceTimer?.cancel();
    await ReadAlongChannel.stop();
    await _sub?.cancel();

    // Stop TTS if it's currently speaking to prevent feedback
    if (_isTtsSpeaking) {
      await _ttsService.stop();
      setState(() {
        _isTtsSpeaking = false;
      });
    }

    setState(() {
      _isListening = false;
      _mic = 0.0;
      _voiceActive = false;
      // Return to idle when stopping
      if (_tutorState == TutorState.listening) {
        _tutorState = TutorState.idle;
        _tutorMessage = '';
      }
    });
  }

  /// Compute 1–3 stars from word scores (Google Read Along style). 3: ≥90% correct, 2: ≥70%, 1: completion.
  int _computeStarsFromScores() {
    if (_words.isEmpty) return 3;
    final correct = List.generate(_words.length, (i) => _scores[i] ?? 0.0)
        .where((s) => s >= 0.7)
        .length;
    final ratio = correct / _words.length;
    if (ratio >= 0.9) return 3;
    if (ratio >= 0.7) return 2;
    return 1; // At least 1 star for completing
  }

  Future<void> _onSentenceDone() async {
    if (_sentenceAdvancing) return;
    _sentenceAdvancing = true;

    await _stop();

    // Update stats - save words read and increment stories completed
    // Uses UserStatsService for offline-first sync to Firebase
    final statsService = UserStatsService();
    final correctWords = _scores.values.where((s) => s >= 0.7).length;
    final language =
        widget.story.language == StoryLanguage.sanskrit ? 'sanskrit' : 'hindi';

    // Track with language-specific counts
    await statsService.incrementWordsRead(correctWords, language: language);
    await statsService.incrementStoriesCompleted(language: language);

    // Compute and save stars (1–3) from accuracy; keep best on re-read. Never reset.
    final stars = _computeStarsFromScores();
    await statsService.setStoryStars(widget.story.id, stars);

    // Track story completion
    await statsService.trackStoryReading(
      storyId: widget.story.id,
      language: language,
      wordPosition: _words.length, // Completed - all words read
      isCompleted: true,
      wordScores: Map<int, double>.from(_scores),
    );

    // Story complete!
    _updateTutorState(
      TutorState.correct,
      TutorMessageService.getStoryCompleteMessage(widget.story.language),
      speak: true,
    );

    // Show celebration animation overlay, then dialog
    await _showCelebrationAnimation();
    _showCompletionDialog(stars: stars);

    // Don't reset _sentenceAdvancing to prevent duplicate dialogs from buffered events
    // Flag will be reset if user taps "Read Again" (calls _loadSentence) or screen is disposed
  }

  Future<void> _startPracticeMode(List<int> wordIndices) async {
    if (wordIndices.isEmpty) return;

    // Reset state for practice mode
    _sentenceAdvancing = false;
    _repeatCount = 0;
    _consecutiveCorrect = 0;
    _isPracticeMode = true; // Enter practice mode

    // Move cursor to first word that needs practice
    _currentWordIndex = wordIndices[0];
    ReadAlongChannel.setCurrentWordIndex(_currentWordIndex);

    // Clear scores for words that need practice (so they can be re-attempted)
    for (final idx in wordIndices) {
      _scores[idx] = 0.0;
      _attempts[idx] = 0;
    }

    // Clear buffer for fresh start
    ReadAlongChannel.clearBuffer();

    // Update tutor state with practice message
    setState(() {
      _tutorState = TutorState.thinking;
      _tutorMessage = widget.story.language == StoryLanguage.sanskrit
          ? "पुनः अभ्यासं कुर्वामः। लोहितवर्णयुक्तानि शब्दान् वदतु।" // "Let's practice again. Speak the red-colored words."
          : "चलो फिर से अभ्यास करते हैं। लाल रंग के शब्द बोलें।"; // "Let's practice again. Speak the red-colored words."
    });

    // Speak the practice message
    await _speakAndWait(_tutorMessage);

    // Start listening
    await _safeResumeListening();
  }

  Future<LottieComposition?> customDecoder(List<int> bytes) {
    return LottieComposition.decodeZip(
      bytes,
      filePicker: (files) => files.firstWhereOrNull(
        (f) => f.name.endsWith('.json') && f.name != 'manifest.json',
      ),
    );
  }

  Future<void> _showCelebrationAnimation() async {
    // Show fullscreen celebration Lottie overlay
    final overlay = OverlayEntry(
      builder: (context) => Material(
        color: Colors.transparent,
        child: SizedBox.expand(
          child: Lottie.asset(
              'assets/animations/tutor/story_celebration.lottie',
              fit: BoxFit.contain,
              repeat: false,
              decoder: customDecoder),
        ),
      ),
    );

    Overlay.of(context).insert(overlay);

    // Auto-remove after 3 seconds
    await Future.delayed(const Duration(seconds: 3));
    overlay.remove();
  }

  // ================= TUTOR HELPER =================
  void _updateTutorState(TutorState state, String message,
      {Duration? duration, bool speak = false}) async {
    _messageTimer?.cancel();
    setState(() {
      _tutorState = state;
      _tutorMessage = message;
    });

    // Only speak if explicitly requested
    if (speak && message.isNotEmpty) {
      // Stop listening before TTS to prevent feedback
      final wasListening = _isListening;
      if (wasListening) {
        await _stop();
      }

      await _speakAndWait(message);

      // Safely resume listening after TTS if it was listening before
      if (wasListening && mounted) {
        await _safeResumeListening();
      }
    }

    // Auto-clear message after duration and return to idle
    if (duration != null) {
      _messageTimer = Timer(duration, () {
        setState(() {
          _tutorState = TutorState.idle;
          _tutorMessage = '';
        });
      });
    }
  }

  void _onTutorTapped() async {
    if (_currentWordIndex >= _words.length) return;

    // Stop listening before TTS
    final wasListening = _isListening;
    if (wasListening) {
      await _stop();
    }

    // Update tutor state visually (don't use speak: true to avoid double lifecycle management)
    setState(() {
      _tutorState = TutorState.thinking;
      _tutorMessage = TutorMessageService.getHelpMessage(widget.story.language);
    });

    // Speak help message, then the word
    await _speakAndWait(_tutorMessage);
    await _speakAndWait(_words[_currentWordIndex]);

    // Safely resume listening after speaking if we were listening before
    if (wasListening && mounted) {
      await _safeResumeListening();
    }
  }

  /// Handle word tap - stops listening, speaks word, then resumes listening
  Future<void> _onWordTapped(String word) async {
    // Always stop listening and TTS before speaking
    // This handles the case where user taps multiple words quickly
    final wasListening = _isListening;
    if (wasListening) {
      await _stop();
    } else if (_isTtsSpeaking) {
      // Even if not listening, stop any ongoing TTS to prevent race conditions
      await _ttsService.stop();
      setState(() {
        _isTtsSpeaking = false;
      });
    }

    // Speak the word
    await _speakAndWait(word);

    // Always resume listening after speaking (this is the expected state when reading)
    // Previously we only resumed if wasListening, but that caused issues with rapid taps
    if (mounted && !_isListening) {
      await _safeResumeListening();
    }
  }

  void _showCompletionDialog({required int stars}) {
    // Calculate statistics - iterate through all words to include those with score 0.0
    final correctWords = List.generate(_words.length, (i) => _scores[i] ?? 0.0)
        .where((s) => s >= 0.7)
        .length;
    final partialWords = List.generate(_words.length, (i) => _scores[i] ?? 0.0)
        .where((s) => s >= 0.5 && s < 0.7)
        .length;
    final errorWords = List.generate(_words.length, (i) => _scores[i] ?? 0.0)
        .where((s) => s < 0.5)
        .length;
    final accuracy =
        _words.isEmpty ? 0.0 : (correctWords / _words.length * 100);

    // Find words that need practice (score < 0.7)
    final wordsNeedingPractice = <int>[];
    for (int i = 0; i < _words.length; i++) {
      final score = _scores[i] ?? 0.0;
      if (score < 0.7) {
        wordsNeedingPractice.add(i);
      }
    }

    // Calculate time taken
    final timeTaken = _startTime != null
        ? DateTime.now().difference(_startTime!)
        : Duration.zero;

    final minutes = timeTaken.inMinutes;
    final seconds = timeTaken.inSeconds % 60;
    final timeString = minutes > 0 ? '${minutes}m ${seconds}s' : '${seconds}s';

    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          // Back button pressed - go back to story selection
          final navigator = Navigator.of(context);
          await _ttsService.stop();
          if (mounted) {
            navigator.pop(); // Close dialog
            navigator.pop(); // Close read along screen
          }
        },
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Trophy icon
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF3CD),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.emoji_events,
                    color: Color(0xFFFFA000),
                    size: 48,
                  ),
                ),
                const SizedBox(height: 20),

                // Title
                const Text(
                  'Story Complete!',
                  style: TextStyle(
                    color: Color(0xFF1F2937),
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 12),

                // Stars (Google Read Along style)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (i) {
                    final earned = i < stars;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        earned
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        color: earned
                            ? const Color(0xFFFFA000)
                            : const Color(0xFFD1D5DB),
                        size: 32,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),

                // Accuracy
                Text(
                  '${accuracy.toStringAsFixed(0)}% Accuracy',
                  style: const TextStyle(
                    color: Color(0xFF6B7280),
                    fontSize: 16,
                    decoration: TextDecoration.none,
                  ),
                ),
                const SizedBox(height: 24),

                // Stats
                _buildStatRow(
                  icon: Icons.timer_outlined,
                  iconColor: const Color(0xFF8B5CF6),
                  iconBgColor: const Color(0xFFF3E8FF),
                  label: 'Time',
                  value: timeString,
                  valueColor: const Color(0xFF1F2937),
                ),
                const SizedBox(height: 12),
                _buildStatRow(
                  icon: Icons.check_circle,
                  iconColor: const Color(0xFF10B981),
                  iconBgColor: const Color(0xFFD1FAE5),
                  label: 'Correct',
                  value: '$correctWords',
                  valueColor: const Color(0xFF10B981),
                ),
                const SizedBox(height: 12),
                _buildStatRow(
                  icon: Icons.circle,
                  iconColor: const Color(0xFFF59E0B),
                  iconBgColor: const Color(0xFFFEF3C7),
                  label: 'Partial',
                  value: '$partialWords',
                  valueColor: const Color(0xFFF59E0B),
                ),
                const SizedBox(height: 12),
                _buildStatRow(
                  icon: Icons.refresh,
                  iconColor: const Color(0xFFEF4444),
                  iconBgColor: const Color(0xFFFEE2E2),
                  label: 'Practice',
                  value: '$errorWords',
                  valueColor: const Color(0xFFEF4444),
                ),
                const SizedBox(height: 28),

                // Buttons
                if (wordsNeedingPractice.isEmpty)
                  // No practice needed - show Done and Read Again
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final navigator = Navigator.of(context);
                            await _ttsService.stop();
                            if (mounted) {
                              navigator.pop();
                              navigator.pop();
                            }
                          },
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(
                                color: Color(0xFFE5E7EB), width: 1.5),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Done',
                            style: TextStyle(
                              color: Color(0xFF6B7280),
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await _loadSentence();
                            await _speakGreeting(); // Speak greeting and start listening
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8B5CF6),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.replay, size: 18),
                              SizedBox(width: 6),
                              Text(
                                'Read Again',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  // Practice needed - show Done, Practice, and Read Again
                  Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () async {
                                final navigator = Navigator.of(context);
                                await _ttsService.stop();
                                if (mounted) {
                                  navigator.pop();
                                  navigator.pop();
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                side: const BorderSide(
                                    color: Color(0xFFE5E7EB), width: 1.5),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                'Done',
                                style: TextStyle(
                                  color: Color(0xFF6B7280),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                Navigator.of(context).pop();
                                await _startPracticeMode(wordsNeedingPractice);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFF59E0B),
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.school, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Practice',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      decoration: TextDecoration.none,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.of(context).pop();
                            await _loadSentence();
                            await _speakGreeting(); // Speak greeting and start listening
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF8B5CF6),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.replay, size: 18),
                              SizedBox(width: 6),
                              Text(
                                'Read Again',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.none,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatRow({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: iconBgColor,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: iconColor, size: 22),
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF6B7280),
            fontSize: 17,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.none,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: 20,
            fontWeight: FontWeight.bold,
            decoration: TextDecoration.none,
          ),
        ),
      ],
    );
  }

  // ================= BUILD =================
  @override
  Widget build(BuildContext context) {
    // Both Hindi and Sanskrit use purple theme
    final accentColor = AppDesign.primaryPurple;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: PopScope(
        onPopInvokedWithResult: (didPop, result) async {
          // Stop TTS when user navigates back
          if (didPop) {
            await _ttsService.stop();
          }
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Container(
            decoration: BoxDecoration(gradient: _bg),
            child: ScreenBackground(
              color: AppDesign.primaryPurple,
              child: Stack(
                children: [
                  // Main content with SafeArea
                  SafeArea(
                    child: Stack(
                      children: [
                        // Main content
                        Column(
                          children: [
                            _buildHeader(),
                            // _buildProgressBar(),
                            _buildMicIndicator(),
                            Expanded(child: _buildWordGrid()),
                            const SizedBox(height: 16),
                          ],
                        ),
                        // Tutor overlay at bottom
                        Positioned(
                          bottom: -10,
                          right: -20,
                          child: ReadingTutor(
                            state: _tutorState,
                            message: _tutorMessage,
                            onTap: _onTutorTapped,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Loading indicator overlay
                  if (_isLoading)
                    Container(
                      color: Colors.black.withValues(alpha: 0.3),
                      child: Center(
                        child: CircularProgressIndicator(
                          valueColor:
                              AlwaysStoppedAnimation<Color>(accentColor),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final wordsRead = _scores.values.where((s) => s >= 0.7).length;
    final progress = _words.isEmpty ? 0.0 : wordsRead / _words.length;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Color(0xFF475569)),
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  // Stop TTS before navigating back
                  await _ttsService.stop();
                  if (mounted) {
                    navigator.pop();
                  }
                },
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      widget.story.title,
                      style: const TextStyle(
                        color: Color(0xFF1E293B),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$wordsRead of ${_words.length} words',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              // Animated Mic button
              GestureDetector(
                onTap: _toggle,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1.0, end: _isListening ? 1.1 : 1.0),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  builder: (context, scale, child) {
                    return Transform.scale(
                      scale: scale,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFFEF4444), Color(0xFFDC2626)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFEF4444)
                                  .withValues(alpha: 0.4),
                              blurRadius: _isListening ? 16 : 8,
                              spreadRadius: _isListening ? 2 : 0,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Icon(
                          _isListening
                              ? Icons.mic_rounded
                              : Icons.mic_off_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          // Animated progress bar
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: progress),
            duration: const Duration(milliseconds: 800),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              return Container(
                height: 8,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    children: [
                      // Progress fill with gradient
                      FractionallySizedBox(
                        widthFactor: value,
                        child: Container(
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Color(0xFF10B981),
                                Color(0xFF059669),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Shimmer effect
                      if (value < 1.0)
                        FractionallySizedBox(
                          widthFactor: value,
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: -1.0, end: 2.0),
                            duration: const Duration(milliseconds: 1500),
                            builder: (context, shimmerValue, child) {
                              return Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment(shimmerValue - 1, 0),
                                    end: Alignment(shimmerValue, 0),
                                    colors: [
                                      Colors.transparent,
                                      Colors.white.withValues(alpha: 0.3),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              );
                            },
                            onEnd: () {
                              if (mounted && value < 1.0) setState(() {});
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // Widget _buildProgressBar() {
  //   final wordsRead = _scores.values.where((s) => s >= 0.7).length;
  //   final progress = _words.isEmpty ? 0.0 : wordsRead / _words.length;
  //   return Padding(
  //     padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
  //     child: Column(
  //       children: [
  //         ClipRRect(
  //           borderRadius: BorderRadius.circular(10),
  //           child: LinearProgressIndicator(
  //             value: progress,
  //             minHeight: 10,
  //             backgroundColor: const Color(0xFFE2E8F0),
  //             valueColor:
  //                 const AlwaysStoppedAnimation<Color>(Color(0xFF10B981)),
  //           ),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildMicIndicator() => MicIndicator(
        mic: _mic,
        voiceActive: _voiceActive,
      );

  Widget _buildWordGrid() => WordGrid(
        displayItems: _displayItems,
        displayToWordIndex: _displayToWordIndex,
        scores: _scores,
        attempts: _attempts,
        currentWordIndex: _currentWordIndex,
        isListening: _isListening,
        onStopListening: _stop,
        onSpeakWord: _onWordTapped,
      );
}
