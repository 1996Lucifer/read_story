import 'dart:async';

class WebAsrController {
  static final WebAsrController _instance = WebAsrController._internal();
  factory WebAsrController() => _instance;
  WebAsrController._internal();

  Stream<Map<String, dynamic>> get events => const Stream.empty();

  Future<void> initialize() async {}
  Future<void> start() async {}
  Future<void> stop() async {}
  void setTargetWords(List<String> words, {String language = 'sanskrit'}) {}
  void setCurrentWordIndex(int index) {}
  void clearBuffer() {}
}
