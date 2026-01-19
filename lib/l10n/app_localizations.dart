import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/language_service.dart';

class AppLocalizations {
  final Locale locale;
  final Locale? actualLocale; // The actual locale to load (may differ from locale)
  Map<String, String> _localizedStrings = {};

  AppLocalizations(this.locale, {this.actualLocale});

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('en', ''), // English
    Locale('hi', ''), // Hindi
    Locale('sa', ''), // Sanskrit
  ];

  Future<bool> load() async {
    // Use actualLocale if provided (for Sanskrit), otherwise use the resolved locale
    final localeToLoad = actualLocale ?? locale;
    String jsonString =
        await rootBundle.loadString('assets/i18n/${localeToLoad.languageCode}.json');
    Map<String, dynamic> jsonMap = json.decode(jsonString);

    _localizedStrings = jsonMap.map((key, value) {
      return MapEntry(key, value.toString());
    });

    return true;
  }

  String translate(String key) {
    return _localizedStrings[key] ?? key;
  }

  // Settings Screen
  String get settings => translate('settings');
  String get customizeReading => translate('customize_reading');
  String get yourAchievements => translate('your_achievements');
  String get readingSettings => translate('reading_settings');
  String get dayStreak => translate('day_streak');
  String get days => translate('days');
  String get stories => translate('stories');
  String get completed => translate('completed');
  String get wordsRead => translate('words_read');
  String get totalWords => translate('total_words');
  String get readingMode => translate('reading_mode');
  String get chooseTutorMode => translate('choose_tutor_mode');
  String get sentenceModeCurrent => translate('sentence_mode_current');
  String get sentenceModeDesc => translate('sentence_mode_desc');
  String get wordModeClassic => translate('word_mode_classic');
  String get wordModeDesc => translate('word_mode_desc');
  String get language => translate('language');
  String get chooseLanguage => translate('choose_language');

  // Tutorial Screen
  String get tutorial => translate('tutorial');
  String get skip => translate('skip');
  String get next => translate('next');
  String get start => translate('start');
  String get viewTutorial => translate('view_tutorial');
  String get tutorialStep1Title => translate('tutorial_step1_title');
  String get tutorialStep1Desc => translate('tutorial_step1_desc');
  String get tutorialStep1Msg => translate('tutorial_step1_msg');
  String get tutorialStep2Title => translate('tutorial_step2_title');
  String get tutorialStep2Desc => translate('tutorial_step2_desc');
  String get tutorialStep2Msg => translate('tutorial_step2_msg');
  String get tutorialStep3Title => translate('tutorial_step3_title');
  String get tutorialStep3Desc => translate('tutorial_step3_desc');
  String get tutorialStep3Msg => translate('tutorial_step3_msg');
  String get tutorialStep4Title => translate('tutorial_step4_title');
  String get tutorialStep4Desc => translate('tutorial_step4_desc');
  String get tutorialStep4Msg => translate('tutorial_step4_msg');
  String get tutorialStep5Title => translate('tutorial_step5_title');
  String get tutorialStep5Desc => translate('tutorial_step5_desc');
  String get tutorialStep5Msg => translate('tutorial_step5_msg');
  String get tutorialStep6Title => translate('tutorial_step6_title');
  String get tutorialStep6Desc => translate('tutorial_step6_desc');
  String get tutorialStep6Msg => translate('tutorial_step6_msg');

  // Difficulty levels
  String get all => translate('all');
  String get beginner => translate('beginner');
  String get intermediate => translate('intermediate');
  String get advanced => translate('advanced');
  String get words => translate('words');

  // Story Selection Screen
  String get welcomeBack => translate('welcome_back');
  String get todaysStories => translate('todays_stories');
  String get allStories => translate('all_stories');
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    // We support en, hi, and sa in our JSON files
    return ['en', 'hi', 'sa'].contains(locale.languageCode);
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    // Check what language the user actually selected via LanguageService
    // This is important because Material might resolve 'sa' to 'hi' for Material widgets,
    // but we still want to load Sanskrit strings for our custom localizations
    final languageService = LanguageService();

    // Load the saved language first to ensure we have the correct locale
    Locale userSelectedLocale = languageService.currentLocale ?? await languageService.loadSavedLanguage();

    AppLocalizations localizations = AppLocalizations(locale, actualLocale: userSelectedLocale);
    await localizations.load();
    return localizations;
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => true;
}
