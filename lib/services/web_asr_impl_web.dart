import 'dart:async';
import 'dart:js_interop';
import 'dart:math';

// ==========================================
// JS INTEROP
// ==========================================

@JS('webASR')
external WebASR get _webASR;

extension type WebASR._(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> init();
  external JSPromise<JSAny?> start(JSFunction callback);
  external void stop();
}

// ==========================================
// CONTROLLER
// ==========================================

class WebAsrController {
  static final WebAsrController _instance = WebAsrController._internal();
  factory WebAsrController() => _instance;
  WebAsrController._internal();

  final _eventController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get events => _eventController.stream;

  bool _initialized = false;
  List<String> _targetWords = [];
  final Map<int, double> _wordScores = {};
  String _accumulatedText = "";

  // Scoring parameters
  static const double _speechThreshold = 0.002;
  static const int _bufferSize = 80;

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      final result = await _webASR.init().toDart;
      _initialized = result.toDart;
      if (_initialized) {
        print("WebAsrController: JS Initialized successfully");
      } else {
        print("WebAsrController: JS Initialization returned false");
      }
    } catch (e) {
      print("WebAsrController: Initialization error: $e");
    }
  }

  Future<void> start() async {
    if (!_initialized) await initialize();

    _accumulatedText = "";

    // Define callback for JS
    // Signature: (double rms, String text)
    // Define callback for JS
    // Signature: (double rms, String text)
    // We use JSAny? to be robust against null/undefined from JS
    final callback = (JSAny? rmsAny, JSAny? textAny) {
      double rms = 0.0;
      if (rmsAny != null && rmsAny.isA<JSNumber>()) {
         rms = (rmsAny as JSNumber).toDartDouble;
      }

      String text = "";
      if (textAny != null && textAny.isA<JSString>()) {
         text = (textAny as JSString).toDart;
      }

      _processResult(rms, text);
    }.toJS;

    await _webASR.start(callback).toDart;
  }

  Future<void> stop() async {
    _webASR.stop();
  }

  void setTargetWords(List<String> words, {String language = 'sanskrit'}) {
    _targetWords = words;
    _wordScores.clear();
    _accumulatedText = "";
    print("WebAsrController: Targets set: $words");
  }

  void setCurrentWordIndex(int index) {
    // Used for window alignment logic if implemented
  }

  void clearBuffer() {
    _accumulatedText = "";
    _wordScores.clear();
  }

  // ==========================================
  // LOGIC PORTED FROM KOTLIN
  // ==========================================

  void _processResult(double rms, String recognized) {
    if (recognized.isNotEmpty) {
      // Clean and accumulate
      final cleaned = recognized.replaceAll(RegExp(r'\s+'), '');
      _accumulatedText += cleaned;

      if (_accumulatedText.length > _bufferSize) {
        _accumulatedText =
            _accumulatedText.substring(_accumulatedText.length - _bufferSize);
      }

      print("WebAsr: Recog='$recognized' | Acc='$_accumulatedText' | RMS=$rms");
    }

    List<double> scores = [];
    if (_targetWords.isNotEmpty && rms > _speechThreshold) {
      scores = _calculateScores(_accumulatedText);
    }

    _eventController.add({
      'rms': rms,
      'recognized': _accumulatedText,
      'scores': scores,
    });
  }

  List<double> _calculateScores(String accumulated) {
    if (_targetWords.isEmpty) return [];

    final scores = List<double>.filled(_targetWords.length, 0.0);
    final accNorm = normalizeText(accumulated).toLowerCase();

    // Ported scoring logic (simplified for Dart)
    // We check if target word exists in accumulated text

    for (int i = 0; i < _targetWords.length; i++) {
      final target = normalizeText(_targetWords[i]).toLowerCase();
      final existingScore = _wordScores[i] ?? 0.0;

      if (target.isEmpty) continue;

      double newScore = 0.0;

      // Method 1: Exact substring match
      if (accNorm.contains(target)) {
        // We found it!
        // Check ratio to ensure it's not just a tiny fragment in a huge buffer?
        // The Kotlin logic uses lengthRatio.
        // Kotlin has logic based on target length.
        // For simplicity: if it's there, it's a match (1.0)
        // unless buffer is huge and word is tiny.

        // Using a simplified heuristic for now:
        newScore = 1.0;
      } else {
        // Method 2: Phonetic / Fuzzy
        // Implementing full phonetic similarity in Dart is complex.
        // We can check if `accNorm` contains a substantial part of `target`.
        // Simple containment check is already done.

        // Check if target is "close" to any substring of accNorm.
        // This requires edit distance on sliding window.
        // For now, let's stick to exact match after normalization, which captures a lot.
      }

      scores[i] = max(newScore, existingScore);
      if (scores[i] > existingScore) {
        _wordScores[i] = scores[i];
      }
    }

    // Fill zeros with existing scores
    for (int i = 0; i < _targetWords.length; i++) {
      if (scores[i] == 0.0) {
        scores[i] = _wordScores[i] ?? 0.0;
      }
    }

    return scores;
  }

  String normalizeText(String text) {
    // Ported from Kotlin normalizeText
    String normalized =
        text; // Dart strings are UTF-16, normalization might be needed if inputs vary

    // Remove spaces, punctuation, digits
    normalized = normalized.replaceAll(RegExp(r'[\s,।॥\|०-९0-9]+'), '');
    normalized = normalized.replaceAll('॑', '');
    normalized = normalized.replaceAll('॒', '');
    normalized = normalized.replaceAll('\u200D', '');
    normalized = normalized.replaceAll('\u200C', '');

    // Normalize vowels
    normalized = normalized.replaceAll('ी', 'ि');
    normalized = normalized.replaceAll('ू', 'ु');
    normalized = normalized.replaceAll('े', 'ा');
    normalized = normalized.replaceAll('ै', 'ा');
    normalized = normalized.replaceAll('ो', 'ा');
    normalized = normalized.replaceAll('ौ', 'ा');

    // Normalize nasal conjuncts
    final consonants = "[कखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसह]";

    normalized =
        normalized.replaceAllMapped(RegExp('म्(?=$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('न्(?=$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('ण्(?=$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('ङ्(?=$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('ञ्(?=$consonants)'), (m) => 'ं');

    normalized =
        normalized.replaceAllMapped(RegExp('म्(?!$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('न्(?!$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('ण्(?!$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('ङ्(?!$consonants)'), (m) => 'ं');
    normalized =
        normalized.replaceAllMapped(RegExp('ञ्(?!$consonants)'), (m) => 'ं');

    // Remove Halants
    normalized =
        normalized.replaceAllMapped(RegExp('्(?!$consonants)'), (m) => '');

    // Visarga
    normalized = normalized.replaceAll('ः', 'ह');

    // Retroflex
    normalized = normalized.replaceAll('ट', 'त');
    normalized = normalized.replaceAll('ड', 'द');
    normalized = normalized.replaceAll('ण', 'न');

    return normalized.trim();
  }
}
