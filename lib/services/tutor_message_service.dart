import 'dart:math';
import '../models/story.dart';

class TutorMessageService {
  static final Random _random = Random();

  // Hindi Messages
  static const List<String> _startMessagesHindi = [
    "चलो साथ पढ़ें!",
    "तैयार हो?",
    "मैं यहाँ मदद के लिए हूँ!",
    "आओ पढ़ने का मज़ा लें!",
  ];

  static const List<String> _listeningMessagesHindi = [
    "मैं सुन रहा हूँ...",
    "बोलो, पढ़ो!",
    "तुम कर सकते हो!",
    "मैं ध्यान से सुन रहा हूँ!",
  ];

  static const List<String> _wordCorrectMessagesHindi = [
    "बहुत बढ़िया!",
    "एकदम सही!",
    "साधु!",
    "शाबाश!",
    "वाह!",
    "बेहतरीन!",
  ];

  static const List<String> _encouragingMessagesHindi = [
    "चलते रहो!",
    "तुम बहुत अच्छा कर रहे हो!",
    "लगभग हो गया!",
    "हार मत मानो!",
    "फिर से कोशिश करो!",
    "अपना समय लो!",
    "तुम कर सकते हो!",
  ];

  static const List<String> _helpMessagesHindi = [
    "मदद के लिए मुझे दबाओ!",
    "मदद चाहिए? मुझे दबाओ!",
    "मैं तुम्हारी मदद करूँगा!",
    "मैं बताता हूँ!",
  ];

  static const List<String> _celebrationMessagesHindi = [
    "शानदार!",
    "तुमने कर दिखाया!",
    "बहुत बढ़िया काम!",
    "मुझे तुम पर गर्व है!",
    "अद्भुत!",
    "तुम तारे हो!",
    "वाह वाह!",
  ];

  static const List<String> _sentenceCompleteMessagesHindi = [
    "वाक्य पूरा!",
    "बहुत अच्छा पढ़ा!",
    "सही वाक्य!",
    "शाबाश! आगे बढ़ो!",
    "उत्तम! अगला!",
  ];

  static const List<String> _storyCompleteMessagesHindi = [
    "कहानी पूरी! शानदार!",
    "तुमने इसे खत्म कर दिया!",
    "सब हो गया! तुम अद्भुत हो!",
    "कहानी पर बहुत अच्छा काम!",
    "तुम पढ़ने के चैंपियन हो!",
  ];

  // Sanskrit Messages
  static const List<String> _startMessagesSanskrit = [
    "आगच्छ सह पठामः!",
    "सज्जः असि किम्?",
    "अहं साहाय्यार्थं अत्र अस्मि!",
    "आगच्छ पठनानन्दं प्राप्नुमः!",
  ];

  static const List<String> _listeningMessagesSanskrit = [
    "अहं शृणोमि...",
    "वद, पठ!",
    "त्वं शक्नोषि!",
    "अहं ध्यानेन शृणोमि!",
  ];

  static const List<String> _wordCorrectMessagesSanskrit = [
    "उत्तमम्!",
    "सम्यक् अस्ति!",
    "साधु!",
    "अभिनन्दनम्!",
    "अति सुन्दरम्!",
    "शोभनम्!",
  ];

  static const List<String> _encouragingMessagesSanskrit = [
    "चल, प्रयत्नं कुरु!",
    "त्वं उत्तमं करोषि!",
    "प्रायः सम्पन्नम्!",
    "मा निराशः भव!",
    "पुनः प्रयत्नं कुरु!",
    "स्वसमयं गृहाण!",
    "त्वं शक्नोषि!",
  ];

  static const List<String> _helpMessagesSanskrit = [
    "साहाय्यार्थं मां स्पृश!",
    "साहाय्यं आवश्यकम्? मां स्पृश!",
    "अहं तव साहाय्यं करोमि!",
    "अहं वदामि!",
  ];

  static const List<String> _celebrationMessagesSanskrit = [
    "अद्भुतम्!",
    "त्वं कृतवान्!",
    "उत्तमं कार्यम्!",
    "अहं त्वयि गर्वितः अस्मि!",
    "आश्चर्यम्!",
    "त्वं नक्षत्रम् असि!",
    "उत्कृष्टम्!",
  ];

  static const List<String> _sentenceCompleteMessagesSanskrit = [
    "वाक्यं सम्पूर्णम्!",
    "उत्तमं पठितम्!",
    "सम्यक् वाक्यम्!",
    "साधु! अग्रे गच्छ!",
    "उत्तमम्! अग्रिमम्!",
  ];

  static const List<String> _storyCompleteMessagesSanskrit = [
    "कथा सम्पूर्णा! अद्भुतम्!",
    "त्वं एतत् सम्पन्नं कृतवान्!",
    "सर्वं सम्पन्नम्! त्वं आश्चर्यजनकः असि!",
    "कथायां उत्तमं कार्यम्!",
    "त्वं पठने विजेता असि!",
  ];

  // Language-aware getters
  static String getStartMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_startMessagesSanskrit)
        : _randomFrom(_startMessagesHindi);
  }

  static String getListeningMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_listeningMessagesSanskrit)
        : _randomFrom(_listeningMessagesHindi);
  }

  static String getWordCorrectMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_wordCorrectMessagesSanskrit)
        : _randomFrom(_wordCorrectMessagesHindi);
  }

  static String getEncouragingMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_encouragingMessagesSanskrit)
        : _randomFrom(_encouragingMessagesHindi);
  }

  static String getHelpMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_helpMessagesSanskrit)
        : _randomFrom(_helpMessagesHindi);
  }

  static String getCelebrationMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_celebrationMessagesSanskrit)
        : _randomFrom(_celebrationMessagesHindi);
  }

  static String getSentenceCompleteMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_sentenceCompleteMessagesSanskrit)
        : _randomFrom(_sentenceCompleteMessagesHindi);
  }

  static String getStoryCompleteMessage([StoryLanguage language = StoryLanguage.hindi]) {
    return language == StoryLanguage.sanskrit
        ? _randomFrom(_storyCompleteMessagesSanskrit)
        : _randomFrom(_storyCompleteMessagesHindi);
  }

  // Get message based on score
  static String getScoreBasedMessage(double score, [StoryLanguage language = StoryLanguage.hindi]) {
    if (score >= 0.9) {
      return getWordCorrectMessage(language);
    } else if (score >= 0.6) {
      if (language == StoryLanguage.sanskrit) {
        return _randomFrom([
          "उत्तमः प्रयत्नः!",
          "भवति!",
          "शोभनः प्रयासः!",
        ]);
      } else {
        return _randomFrom([
          "अच्छी कोशिश!",
          "हो रहा है!",
          "बढ़िया प्रयास!",
        ]);
      }
    } else {
      return getEncouragingMessage(language);
    }
  }

  // Get message for struggling (when auto-repeat is triggered)
  static String getStrugglingMessage(int attemptCount, [StoryLanguage language = StoryLanguage.hindi]) {
    if (language == StoryLanguage.sanskrit) {
      if (attemptCount == 1) {
        return "अहं साहाय्यं करोमि! शृणु...";
      } else if (attemptCount == 2) {
        return "पुनः एकवारं प्रयत्नं कुरु!";
      } else {
        return "त्वं करिष्यसि! प्रयत्नं कुर्वन् तिष्ठ!";
      }
    } else {
      if (attemptCount == 1) {
        return "मैं मदद करता हूँ! सुनो...";
      } else if (attemptCount == 2) {
        return "एक बार और कोशिश करो!";
      } else {
        return "तुम कर लोगे! कोशिश करते रहो!";
      }
    }
  }

  static String _randomFrom(List<String> messages) {
    return messages[_random.nextInt(messages.length)];
  }
}
