import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service to help with language-specific keyboard configuration and guidance
class KeyboardHelperService {
  static const String _keyboardHintPrefix = 'keyboard_hint_dismissed_';

  /// Show keyboard guidance dialog for the selected language
  /// This helps users enable or download the appropriate keyboard
  Future<void> showKeyboardGuidance(
    BuildContext context,
    String languageCode,
  ) async {
    // Check if user has already dismissed this hint
    final shouldShow = await shouldShowKeyboardHint(languageCode);
    if (!shouldShow) return;

    if (!context.mounted) return;

    final languageName = languageCode == 'sa' ? 'Sanskrit' : 'Hindi';
    final nativeName = languageCode == 'sa' ? 'संस्कृतम्' : 'हिंदी';

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.keyboard, color: Colors.blue),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '$nativeName कीबोर्ड सक्षम करें',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'इस ऐप का उपयोग करने के लिए, कृपया अपने डिवाइस पर $nativeName कीबोर्ड सक्षम करें।',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              _buildPlatformInstructions(languageCode, languageName),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _dismissKeyboardHint(languageCode);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('फिर मत दिखाओ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('समझ गया'),
          ),
        ],
      ),
    );
  }

  /// Build platform-specific instructions for enabling keyboard
  Widget _buildPlatformInstructions(String languageCode, String languageName) {
    final isIOS = Platform.isIOS;
    final isAndroid = Platform.isAndroid;

    if (isIOS) {
      return _buildIOSInstructions(languageName);
    } else if (isAndroid) {
      return _buildAndroidInstructions(languageName, languageCode);
    } else {
      return const Text(
          'कृपया अपने डिवाइस की सेटिंग्स में कीबोर्ड सक्षम करें।');
    }
  }

  Widget _buildIOSInstructions(String languageName) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '📱 iOS पर कीबोर्ड सक्षम करें:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('1. Settings खोलें'),
          const Text('2. General → Keyboard → Keyboards पर जाएं'),
          const Text('3. "Add New Keyboard" पर टैप करें'),
          Text('4. "$languageName" चुनें'),
          const SizedBox(height: 8),
          const Text(
            '💡 टाइप करते समय 🌐 बटन दबाकर कीबोर्ड बदलें',
            style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  Widget _buildAndroidInstructions(String languageName, String languageCode) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🤖 Android पर कीबोर्ड सक्षम करें:',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('1. Settings खोलें'),
          const Text('2. System → Languages & input पर जाएं'),
          const Text('3. Virtual keyboard → Gboard चुनें'),
          const Text('4. Languages → Add keyboard'),
          Text('5. "$languageName" चुनें'),
          const SizedBox(height: 8),
          if (languageCode == 'sa') ...[
            const Text(
              '⚠️ यदि Sanskrit उपलब्ध नहीं है, तो Google Indic Keyboard या Multiling Keyboard डाउनलोड करें।',
              style: TextStyle(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: Colors.orange,
              ),
            ),
            const SizedBox(height: 4),
          ],
          const Text(
            '💡 टाइप करते समय स्पेस बार को स्वाइप करके कीबोर्ड बदलें',
            style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  /// Get appropriate TextInputType for the language
  TextInputType getInputTypeForLanguage(String languageCode) {
    // For Devanagari script (Hindi/Sanskrit), use text input
    return TextInputType.text;
  }

  /// Get appropriate keyboard appearance for the language
  Brightness getKeyboardBrightness() {
    return Brightness.light;
  }

  /// Check if keyboard hint should be shown for this language
  Future<bool> shouldShowKeyboardHint(String languageCode) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_keyboardHintPrefix$languageCode';
    final dismissed = prefs.getBool(key);
    return dismissed == null || !dismissed;
  }

  /// Mark keyboard hint as dismissed for this language
  Future<void> _dismissKeyboardHint(String languageCode) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_keyboardHintPrefix$languageCode';
    await prefs.setBool(key, true);
  }

  /// Get localized hint text for input field
  String getHintText(String languageCode) {
    switch (languageCode) {
      case 'sa':
        return 'संस्कृतम् में लिखें...';
      case 'hi':
        return 'हिंदी में लिखें...';
      default:
        return 'यहाँ लिखें...';
    }
  }

  /// Get localized placeholder for custom word input
  String getCustomWordPlaceholder(String languageCode) {
    switch (languageCode) {
      case 'sa':
        return 'उदा., नमः';
      case 'hi':
        return 'उदा., नमस्ते';
      default:
        return 'उदा., शब्द';
    }
  }
}
