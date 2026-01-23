import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_tts/flutter_tts.dart';

/// Centralized TTS service that handles Text-to-Speech functionality
/// with Samsung device compatibility fixes
class TtsService {
  final FlutterTts _tts = FlutterTts();
  Completer<void>? _ttsCompleter;
  bool _isSpeaking = false;
  bool _isInitialized = false;

  // Singleton pattern for shared TTS instance
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  TtsService._internal();

  bool get isSpeaking => _isSpeaking;
  bool get isInitialized => _isInitialized;

  /// Update TTS handlers (can be called even after initialization)
  void _updateHandlers({
    Function()? onStart,
    Function()? onComplete,
    Function(String)? onError,
  }) {
    _tts.setStartHandler(() {
      print('🔊 TTS started');
      _isSpeaking = true;
      onStart?.call();
    });

    _tts.setCompletionHandler(() {
      print('✅ TTS completed');
      _isSpeaking = false;
      _ttsCompleter?.complete();
      _ttsCompleter = null;
      onComplete?.call();
    });

    _tts.setErrorHandler((msg) {
      print('❌ TTS error: $msg');
      _isSpeaking = false;
      _ttsCompleter?.complete();
      _ttsCompleter = null;
      onError?.call(msg);
    });
  }

  /// Initialize TTS with Samsung device compatibility
  Future<void> initialize({
    String language = 'hi-IN',
    double speechRate = 0.35,
    double pitch = 1.0,
    double volume = 1.0,
    Function()? onStart,
    Function()? onComplete,
    Function(String)? onError,
  }) async {
    // Always update callbacks even if already initialized
    // This ensures new screens get their callbacks registered
    _updateHandlers(onStart: onStart, onComplete: onComplete, onError: onError);

    if (_isInitialized) {
      print('⚠️ TTS already initialized, updated callbacks only');
      return;
    }

    try {
      // Platform specific initialization
      if (!kIsWeb) {
        if (Platform.isIOS) {
          // iOS-specific: Set shared audio instance for better compatibility
          await _tts.setSharedInstance(true);
          print('📱 iOS: Set shared audio instance');
        }
        if (Platform.isAndroid) {
          // CRITICAL: Samsung devices default to com.samsung.SMT which causes silence
          // Must explicitly set Google TTS engine for Samsung devices
          final engines = await _tts.getEngines.timeout(
            const Duration(seconds: 3),
            onTimeout: () {
              print('⚠️ getEngines timed out, using default engine');
              return [];
            },
          );
          print('📱 Available TTS engines: $engines');

          final defaultEngine = await _tts.getDefaultEngine.timeout(
            const Duration(seconds: 2),
            onTimeout: () {
              print('⚠️ getDefaultEngine timed out');
              return 'unknown';
            },
          );
          print('📱 Default TTS engine: $defaultEngine');

          // Force Google TTS engine (works reliably on all devices)
          if (engines.contains('com.google.android.tts')) {
            await _tts.setEngine('com.google.android.tts');
            print('✅ Using Google TTS engine');
          } else if (engines.contains('com.samsung.SMT')) {
            // Samsung TTS as fallback (but may not work on newer devices)
            await _tts.setEngine('com.samsung.SMT');
            print('⚠️ Using Samsung TTS engine (may not work)');
          } else {
            print(
                '⚠️ No preferred TTS engine found, using default: $defaultEngine');
          }
        }
      }

      // Check if language is available (with timeout to prevent hanging)
      try {
        final languages = await _tts.getLanguages.timeout(
          const Duration(seconds: 2),
          onTimeout: () {
            print(
                '⚠️ getLanguages timed out after 2 seconds, skipping language check');
            return [];
          },
        );
        print('📱 Available languages: ${languages.length} total');
        if (languages.isNotEmpty && !languages.contains(language)) {
          print(
              '⚠️ WARNING: $language not available! Available: ${languages.take(10).join(", ")}');
        }
      } catch (e) {
        print('⚠️ Failed to get languages (non-critical): $e');
        // Continue initialization - language check is not critical
      }

      // Configure TTS settings
      await _tts.setLanguage(language);
      await _tts.setSpeechRate(speechRate);
      await _tts.setPitch(pitch);
      await _tts.setVolume(volume);

      // On Web, awaitSpeakCompletion(true) can cause issues depending on browser policy
      // It is safer to use false and rely on completion handlers
      if (!kIsWeb) {
        await _tts.awaitSpeakCompletion(true);
      } else {
        await _tts.awaitSpeakCompletion(false);
      }

      // Handlers already set up via _updateHandlers call at start of initialize()

      _isInitialized = true;
      print('✅ TTS service initialized successfully');
    } catch (e) {
      print('❌ TTS initialization failed: $e');
      _isInitialized = false;
      rethrow;
    }
  }

  /// Fix pronunciation issues for Sanskrit text
  /// Handles retroflex consonants and halants that TTS engines often mispronounce
  String _fixSanskritPronunciation(String text) {
    var fixed = text;

    // Fix 1: Halants at word boundaries
    // Pattern: consonant + halant at word boundary or end of string
    // Example: "षड्" → "षड" (TTS will pronounce as "shad")
    final consonants = 'कखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसह';
    fixed = fixed.replaceAllMapped(
      RegExp('([$consonants])्(?=\\s|\\।|\\॥|\$)'),
      (match) => match.group(1)!,
    );

    // Fix 2: Retroflex consonants after long vowels
    // Problem: TTS drops retroflex ड, ढ, ट, ठ, ण after long vowels (ी, ू, ा, े, ै, ो, ौ)
    // Solution: Add ZWNJ (Zero-Width Non-Joiner) to force pronunciation
    // Example: "क्रीडति" → "क्री‌डति" (ZWNJ forces ड pronunciation)
    const zwnj = '\u200C'; // Zero-Width Non-Joiner
    final retroflexConsonants = 'टठडढण';
    final longVowelMatras = 'ीूाेैोौ';

    // Insert ZWNJ after long vowel + retroflex consonant pattern
    fixed = fixed.replaceAllMapped(
      RegExp('([$longVowelMatras])([$retroflexConsonants])'),
      (match) => '${match.group(1)}$zwnj${match.group(2)}',
    );

    return fixed;
  }

  /// Speak text and wait for completion
  Future<void> speak(String text) async {
    if (!_isInitialized) {
      print('❌ TTS not initialized, cannot speak');
      return;
    }

    if (text.isEmpty) {
      print('⚠️ Empty text, skipping TTS');
      return;
    }

    try {
      // Fix Sanskrit pronunciation issues (halants, retroflex consonants, etc.)
      final fixedText = _fixSanskritPronunciation(text);
      if (fixedText != text) {
        print('🔧 TTS fix: "$text" → "$fixedText"');
      }

      // Debug: Log what we're about to speak
      print('🗣️ TTS speaking: "$fixedText"');

      // Create a new completer for this speech
      _ttsCompleter = Completer<void>();

      // Start speaking
      final result = await _tts.speak(fixedText);
      print('🔊 TTS speak() returned: $result');

      // Wait for completion handler to be called
      await _ttsCompleter!.future;
    } catch (e) {
      print('❌ TTS speak error: $e');
      _ttsCompleter?.complete();
      _ttsCompleter = null;
    }
  }

  /// Stop current speech immediately
  Future<void> stop() async {
    if (_isSpeaking) {
      await _tts.stop();
      _isSpeaking = false;
      _ttsCompleter?.complete();
      _ttsCompleter = null;
    }
  }

  /// Change language (useful for multi-language apps)
  Future<void> setLanguage(String language) async {
    await _tts.setLanguage(language);
    print('🌐 TTS language changed to: $language');
  }

  /// Change speech rate
  Future<void> setSpeechRate(double rate) async {
    await _tts.setSpeechRate(rate);
  }

  /// Change pitch
  Future<void> setPitch(double pitch) async {
    await _tts.setPitch(pitch);
  }

  /// Get available engines
  Future<List<dynamic>> getEngines() async {
    return await _tts.getEngines;
  }

  /// Get available languages
  Future<List<dynamic>> getLanguages() async {
    return await _tts.getLanguages;
  }

  /// Dispose and cleanup
  void dispose() {
    _tts.stop();
    _ttsCompleter?.complete();
    _ttsCompleter = null;
    _isSpeaking = false;
    _isInitialized = false;
  }
}
