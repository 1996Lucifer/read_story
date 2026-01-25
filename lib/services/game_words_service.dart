import 'varna_decomposition_service.dart';
import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';

/// Fetches word lists for the Word Scramble game from Firebase Remote Config,
/// with local fallback when remote is empty or unavailable.
///
/// Remote Config parameter: `game_words`
/// JSON format: `{"en":["word1","word2",...],"hi":[...],"sa":[...]}`
/// You can add/update words in Firebase Console → Remote Config anytime.
class GameWordsService {
  static const String _remoteConfigKey = 'game_words';
  static const String _varnaConfigKey = 'varna_words';

  /// Local fallback words (used when remote is empty or fetch fails).
  static const Map<String, List<String>> _localWords = {
    'en': [
      'water',
      'hello',
      'book',
      'happy',
      'story',
      'learn',
      'read',
      'apple',
      'mango',
      'tree',
      'flower',
      'sun',
      'moon',
      'star',
      'bird',
      'fish',
      'house',
      'school',
      'friend',
      'mother',
      'father',
      'river',
      'night',
      'light',
      'cloud',
      'earth',
      'peace',
      'smile',
      'heart',
      'dream',
    ],
    'hi': [
      'पानी',
      'खाना',
      'पेड़',
      'फूल',
      'आम',
      'सूरज',
      'किताब',
      'घर',
      'पढ़ना',
      'स्कूल',
      'माता',
      'पिता',
      'बच्चा',
      'हाथी',
      'घोड़ा',
      'केला',
      'नीला',
      'लाल',
      'पीला',
      'अच्छा',
      'चाँद',
      'तारा',
      'नदी',
      'रात',
      'दिन',
      'रोशनी',
      'बादल',
      'धरती',
      'दोस्त',
      'प्यार',
    ],
    'sa': [
      'जल',
      'अहं',
      'सः',
      'सा',
      'वन',
      'फल',
      'गज',
      'अश्व',
      'पठति',
      'गच्छामि',
      'विद्या',
      'गुरु',
      'छात्र',
      'पुष्प',
      'वृक्ष',
      'दीप',
      'अन्न',
      'सूर्य',
      'चन्द्र',
      'नमस्कार',
      'सत्य',
      'धर्म',
      'प्रेम',
      'शान्ति',
      'स्मित',
      'हृदय',
      'स्वप्न',
      'रात्रि',
      'दिवस',
      'मित्र',
    ],
  };

  /// Returns words for [languageCode]. Uses Remote Config when available;
  /// falls back to local words when remote is empty or errors.
  Future<List<String>> getWordsForLanguage(String code) async {
    final local = List<String>.from(_localWords[code] ?? _localWords['en']!);

    try {
      final rc = FirebaseRemoteConfig.instance;
      final json = rc.getString(_remoteConfigKey);
      if (json.isEmpty || json == '{}') return local;

      final map = jsonDecode(json) as Map<String, dynamic>;
      final raw = map[code];
      if (raw == null) return local;

      final list = raw is List
          ? raw
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList()
          : <String>[];
      if (list.isEmpty) return local;

      return list;
    } catch (e) {
      print('⚠️ GameWordsService: $e');
      return local;
    }
  }

  /// Returns words for Varna Vichchhed. Uses Remote Config when available;
  /// falls back to [VarnaVichchhedExamples.words] when remote is empty or errors.
  Future<List<Map<String, dynamic>>> getVarnaWords() async {
    // Default fallback
    final local = VarnaVichchhedExamples.words;

    try {
      final rc = FirebaseRemoteConfig.instance;
      final json = rc.getString(_varnaConfigKey);

      if (json.isEmpty || json == '{}') return local;

      // Expecting a list of objects in JSON: [{"word": "कमल", "meaning": "lotus", "level": 1}, ...]
      final list = jsonDecode(json);
      if (list is! List) return local;

      final parsed = list.map((e) => e as Map<String, dynamic>).toList();
      if (parsed.isEmpty) return local;

      return parsed;
    } catch (e) {
      print('⚠️ GameWordsService (Varna): $e');
      return local;
    }
  }
}
