import 'dart:async';

import 'package:flutter/services.dart';

class ReadAlongChannel {
  static const MethodChannel _method = MethodChannel('read_along/methods');
  static const EventChannel _events = EventChannel('read_along/events');

  /// Start audio recording and recognition
  static Future<void> start() async {
    await _method.invokeMethod('start');
  }

  /// Stop audio recording and recognition
  static Future<void> stop() async {
    await _method.invokeMethod('stop');
  }

  /// Set target words for the current sentence
  /// This tells the native side which words to listen for
  /// language: 'sanskrit' or 'hindi' to choose recognition engine
  static Future<void> setTargetWords(List<String> words, {String language = 'sanskrit'}) async {
    await _method.invokeMethod('setTargetWords', {
      'words': words,
      'language': language,
    });
  }

  /// Set the current word index
  /// This tells the native side which word the user is currently reading
  /// In sentence mode, this doesn't clear the buffer - allowing continuous reading
  static Future<void> setCurrentWordIndex(int index) async {
    await _method.invokeMethod('setCurrentWordIndex', {'index': index});
  }

  /// Clear the accumulated text buffer and word scores
  /// Use this when starting a new sentence or when user wants to retry
  static Future<void> clearBuffer() async {
    await _method.invokeMethod('clearBuffer');
  }

  /// Stream of recognition results
  /// Returns Map with:
  ///   - 'rms': double (audio level)
  ///   - 'recognized': String (full recognized text)
  ///   - 'scores': List<double> (per-word confidence scores)
  static Stream<Map<String, dynamic>> scores() {
    return _events
        .receiveBroadcastStream()
        .map((e) => Map<String, dynamic>.from(e));
  }
}
