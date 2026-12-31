import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:read_story/services/web_asr_controller.dart';
import 'package:read_story/services/word_sound_scorer.dart';

class ReadAlongChannel {
  static const MethodChannel _method = MethodChannel('read_along/methods');
  static const EventChannel _events = EventChannel('read_along/events');

  /// Word scoring happens here, once, for Android, iOS and web alike. The
  /// platforms only deliver the recognised text.
  static final WordSoundScorer _scorer = WordSoundScorer();

  /// Resets under way on the platform side. Until they finish, events may
  /// still carry text from before the reset, which must not be scored.
  static int _pendingResets = 0;

  static Future<void> _resetting(Future<void> Function() action) async {
    _pendingResets++;
    try {
      await action();
    } finally {
      _pendingResets--;
    }
  }

  /// Start audio recording and recognition
  static Future<void> start() {
    _scorer.reset();
    return _resetting(() async {
      if (kIsWeb) {
        await WebAsrController().start();
      } else {
        await _method.invokeMethod('start');
      }
    });
  }

  /// Stop audio recording and recognition
  static Future<void> stop() async {
    if (kIsWeb) {
      await WebAsrController().stop();
    } else {
      await _method.invokeMethod('stop');
    }
  }

  /// Set target words for the current sentence
  /// This tells the native side which words to listen for
  /// language: 'sanskrit' or 'hindi' to choose recognition engine
  /// mode: 'word', 'sentence', or 'fluent' to adjust matching logic
  static Future<void> setTargetWords(List<String> words,
      {String language = 'sanskrit', String mode = 'word'}) {
    _scorer.setTargets(words, mode: mode);
    return _resetting(() async {
      if (kIsWeb) {
        WebAsrController().setTargetWords(words, language: language);
      } else {
        await _method.invokeMethod('setTargetWords', {
          'words': words,
          'language': language,
          'mode': mode,
        });
      }
    });
  }

  /// Set the current word index
  /// This tells the native side which word the user is currently reading
  /// In sentence mode, this doesn't clear the buffer - allowing continuous reading
  static Future<void> setCurrentWordIndex(int index) async {
    _scorer.setCurrentIndex(index);
    if (kIsWeb) {
      WebAsrController().setCurrentWordIndex(index);
    } else {
      await _method.invokeMethod('setCurrentWordIndex', {'index': index});
    }
  }

  /// Clear the accumulated text buffer and word scores
  /// Use this when starting a new sentence or when user wants to retry
  static Future<void> clearBuffer() {
    _scorer.reset();
    return _resetting(() async {
      if (kIsWeb) {
        WebAsrController().clearBuffer();
      } else {
        await _method.invokeMethod('clearBuffer');
      }
    });
  }

  /// Stream of recognition results
  /// Returns Map with:
  ///   - 'rms': double (audio level)
  ///   - 'recognized': String (full recognized text)
  ///   - 'scores': List<double> (per-word confidence scores)
  static Stream<Map<String, dynamic>> scores() {
    final events = kIsWeb
        ? WebAsrController().events
        : _events
            .receiveBroadcastStream()
            .map((e) => Map<String, dynamic>.from(e as Map));
    return events.map(_withScores);
  }

  static Map<String, dynamic> _withScores(Map<String, dynamic> event) {
    final text = event['recognized'];
    final hasText = text is String && text.isNotEmpty && _pendingResets == 0;
    return {
      ...event,
      'scores': hasText ? _scorer.update(text) : const <double>[],
    };
  }
}
