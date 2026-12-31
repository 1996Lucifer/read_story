import 'dart:async';
import 'dart:js_interop';

// ==========================================
// JS INTEROP
// ==========================================

@JS('webASR')
external WebASR get _webASR;

extension type WebASR._(JSObject _) implements JSObject {
  external JSPromise<JSBoolean> init();
  external JSPromise<JSAny?> start(JSFunction callback);
  external void stop();
  external void reset();
  external void setLanguage(String code);
  external bool get sendsFullText;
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
  String _accumulatedText = "";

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

    clearBuffer();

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
    _webASR.setLanguage(language == 'hindi' ? 'hi' : 'sa');
    clearBuffer();
  }

  void setCurrentWordIndex(int index) {
    // Used for window alignment logic if implemented
  }

  void clearBuffer() {
    _accumulatedText = "";
    _webASR.reset();
  }

  // ==========================================
  // TEXT BUFFER (words are scored in ReadAlongChannel)
  // ==========================================

  void _processResult(double rms, String recognized) {
    if (recognized.isNotEmpty && _webASR.sendsFullText) {
      _accumulatedText = recognized;
    } else if (recognized.isNotEmpty) {
      // Clean and accumulate
      final cleaned = recognized.replaceAll(RegExp(r'\s+'), '');
      _accumulatedText += cleaned;

      if (_accumulatedText.length > _bufferSize) {
        _accumulatedText =
            _accumulatedText.substring(_accumulatedText.length - _bufferSize);
      }

      print("WebAsr: Recog='$recognized' | Acc='$_accumulatedText' | RMS=$rms");
    }

    _eventController.add({
      'rms': rms,
      'recognized': _accumulatedText,
    });
  }
}
