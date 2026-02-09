import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'keyboard_helper_service.dart';

class LanguageService extends ChangeNotifier {
  static const String _languageKey = 'selected_language';
  Locale? _currentLocale;

  // Singleton pattern to ensure single instance across app
  static final LanguageService _instance = LanguageService._internal();
  factory LanguageService() => _instance;
  LanguageService._internal();

  Locale? get currentLocale => _currentLocale;

  Future<Locale> loadSavedLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    final languageCode = prefs.getString(_languageKey);

    if (languageCode != null) {
      _currentLocale = Locale(languageCode);
    } else {
      // Default to Hindi if no preference is saved
      _currentLocale = const Locale('hi');
    }

    return _currentLocale!;
  }

  Future<void> changeLanguage(String languageCode,
      [BuildContext? context]) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, languageCode);
    _currentLocale = Locale(languageCode);
    notifyListeners();

    // Show keyboard guidance if context is provided
    if (context != null && context.mounted) {
      // Import will be added at top of file
      final keyboardHelper = KeyboardHelperService();
      await keyboardHelper.showKeyboardGuidance(context, languageCode);
    }
  }

  String getLanguageName(String code) {
    switch (code) {
      case 'hi':
        return 'हिंदी (Hindi)';
      case 'sa':
        return 'संस्कृतम् (Sanskrit)';
      default:
        return 'हिंदी (Hindi)';
    }
  }
}
