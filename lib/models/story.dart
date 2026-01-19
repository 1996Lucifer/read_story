/// Language options for the app
enum StoryLanguage {
  sanskrit,
  hindi,
}

/// Difficulty levels for stories
enum StoryDifficulty {
  beginner, // Simple words, short sentences
  intermediate, // Medium complexity
  advanced, // Complex sentences, sandhi rules
}

/// Represents a story/passage for reading practice
class Story {
  final String id;
  final String title;
  final String titleTranslation;
  final StoryLanguage language;
  final StoryDifficulty difficulty;
  final List<String> sentences;
  final String? imageAsset;
  final String? description;

  const Story({
    required this.id,
    required this.title,
    required this.titleTranslation,
    required this.language,
    required this.difficulty,
    required this.sentences,
    this.imageAsset,
    this.description,
  });

  /// Get all words from all sentences
  List<String> get allWords {
    return sentences
        .expand((s) => s.split(' '))
        .where((w) => w.isNotEmpty)
        .toList();
  }

  /// Get total word count
  int get wordCount => allWords.length;

  /// Get difficulty color
  int get difficultyColor {
    switch (difficulty) {
      case StoryDifficulty.beginner:
        return 0xFF4CAF50; // Green
      case StoryDifficulty.intermediate:
        return 0xFFFF9800; // Orange
      case StoryDifficulty.advanced:
        return 0xFFF44336; // Red
    }
  }

  /// Get difficulty label
  String get difficultyLabel {
    switch (difficulty) {
      case StoryDifficulty.beginner:
        return 'Beginner';
      case StoryDifficulty.intermediate:
        return 'Intermediate';
      case StoryDifficulty.advanced:
        return 'Advanced';
    }
  }

  /// Create Story from JSON
  factory Story.fromJson(Map<String, dynamic> json) {
    return Story(
      id: json['id'] as String,
      title: json['title'] as String,
      titleTranslation: json['titleTranslation'] as String? ?? '',
      language: _parseLanguage(json['language'] as String),
      difficulty: _parseDifficulty(json['difficulty'] as String),
      sentences: List<String>.from(json['sentences'] as List),
      imageAsset: json['imageAsset'] as String?,
      description: json['description'] as String?,
    );
  }

  /// Convert Story to JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'titleTranslation': titleTranslation,
      'language': language.name,
      'difficulty': difficulty.name,
      'sentences': sentences,
      'imageAsset': imageAsset,
      'description': description,
    };
  }

  /// Parse language from string
  static StoryLanguage _parseLanguage(String language) {
    switch (language.toLowerCase()) {
      case 'sanskrit':
      case 'sa':
        return StoryLanguage.sanskrit;
      case 'hindi':
      case 'hi':
        return StoryLanguage.hindi;
      default:
        return StoryLanguage.hindi;
    }
  }

  /// Parse difficulty from string
  static StoryDifficulty _parseDifficulty(String difficulty) {
    switch (difficulty.toLowerCase()) {
      case 'beginner':
        return StoryDifficulty.beginner;
      case 'intermediate':
        return StoryDifficulty.intermediate;
      case 'advanced':
        return StoryDifficulty.advanced;
      default:
        return StoryDifficulty.beginner;
    }
  }
}

/// Story library with pre-built stories
class StoryLibrary {
  static const List<Story> sanskritStories = [
    // Beginner Sanskrit Stories
    Story(
      id: 'san_beginner_1',
      title: 'सरल वाक्यानि',
      titleTranslation: 'Simple Sentences',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Basic Sanskrit sentences for beginners',
      sentences: [
        'अहं गच्छामि',
        'सः पठति',
        'सा खादति',
        'बालकः क्रीडति',
      ],
    ),
    Story(
      id: 'san_beginner_2',
      title: 'विद्यालयः',
      titleTranslation: 'The School',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Going to school',
      sentences: [
        'अहं विद्यालयं गच्छामि',
        'गुरुः पाठयति',
        'छात्राः पठन्ति',
        'विद्या ददाति विनयम्',
      ],
    ),
    Story(
      id: 'san_beginner_3',
      title: 'फलानि',
      titleTranslation: 'Fruits',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Names of fruits',
      sentences: [
        'एतत् आम्रम्',
        'एतत् कदलीफलम्',
        'एतत् नारङ्गम्',
        'फलानि मधुराणि',
      ],
    ),
    Story(
      id: 'san_beginner_4',
      title: 'मम परिवारः',
      titleTranslation: 'My Family',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Introduction to family members',
      sentences: [
        'अयं मम पिता',
        'इयं मम माता',
        'अयं मम भ्राता',
        'सर्वे मिलित्वा वसन्ति',
      ],
    ),
    Story(
      id: 'san_beginner_5',
      title: 'प्राणिनः',
      titleTranslation: 'Animals',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple animal names',
      sentences: [
        'एषः गजः',
        'एषः अश्वः',
        'एषः कुक्कुरः',
        'सर्वे प्राणिनः सुन्दराः',
      ],
    ),
    Story(
      id: 'san_beginner_6',
      title: 'वृक्षाः',
      titleTranslation: 'Trees',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'About trees and nature',
      sentences: [
        'वृक्षः महान् अस्ति',
        'पत्राणि हरितानि सन्ति',
        'पुष्पाणि सुन्दराणि सन्ति',
        'छाया शीतला अस्ति',
      ],
    ),

    // Intermediate Sanskrit Stories
    Story(
      id: 'san_inter_1',
      title: 'पिपासितः काकः',
      titleTranslation: 'The Thirsty Crow',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Classic story of the clever crow',
      sentences: [
        'एकः काकः पिपासितः आसीत्',
        'सः जलार्थम् अटति स्म',
        'एकं घटं दृष्टवान्',
        'घटे अल्पं जलम् आसीत्',
        'सः पाषाणान् क्षिपति',
        'जलं उपरि आगतम्',
        'काकः जलं पीतवान्',
      ],
    ),
    Story(
      id: 'san_inter_2',
      title: 'सिंहः मूषकः च',
      titleTranslation: 'The Lion and the Mouse',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Friendship knows no size',
      sentences: [
        'एकः सिंहः वने निवसति स्म',
        'एकदा सः निद्रां करोति स्म',
        'एकः मूषकः तस्य उपरि धावति',
        'सिंहः क्रुद्धः अभवत्',
        'मूषकः क्षमाम् अयाचत',
        'सिंहः तं मुक्तवान्',
      ],
    ),
    Story(
      id: 'san_inter_3',
      title: 'वानरः च मकराः',
      titleTranslation: 'The Monkey and the Crocodile',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Story of wit and survival',
      sentences: [
        'एकः वानरः वृक्षे निवसति स्म',
        'सः प्रतिदिनं फलानि खादति',
        'नद्यां एकः मकरः तिष्ठति स्म',
        'वानरः मकराय फलानि ददाति',
        'तौ मित्रे अभवताम्',
        'एकदा मकरः वानरम् आमन्त्रयति',
        'वानरः बुद्ध्या आत्मानं रक्षति',
      ],
    ),
    Story(
      id: 'san_inter_4',
      title: 'ऋतवः',
      titleTranslation: 'The Seasons',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Description of seasons',
      sentences: [
        'वसन्ते पुष्पाणि विकसन्ति',
        'ग्रीष्मे सूर्यः तीव्रः भवति',
        'वर्षासु जलं वर्षति',
        'शरदि आकाशः निर्मलः भवति',
        'हेमन्ते शीतं भवति',
        'षड् ऋतवः सुन्दराः सन्ति',
      ],
    ),
    Story(
      id: 'san_inter_5',
      title: 'मम दिनचर्या',
      titleTranslation: 'My Daily Routine',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Daily activities',
      sentences: [
        'अहं प्रातः षडवादने उत्तिष्ठामि',
        'स्नानं कृत्वा पूजां करोमि',
        'ततः अहं विद्यालयं गच्छामि',
        'दिने अहं गृहकार्यं करोमि',
        'सायं क्रीडामि',
        'रात्रौ भोजनं खादित्वा शयने गच्छामि',
      ],
    ),
    Story(
      id: 'san_inter_6',
      title: 'दीपावली',
      titleTranslation: 'Diwali Festival',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Festival of lights',
      sentences: [
        'दीपावली प्रकाशस्य उत्सवः अस्ति',
        'वयं गृहाणि स्वच्छानि कुर्मः',
        'सर्वत्र दीपाः प्रज्वलन्ति',
        'बालकाः स्फोटकानि क्रीडन्ति',
        'वयं मिष्टान्नानि खादामः',
        'सर्वे जनाः आनन्देन उत्सवं मन्यन्ते',
      ],
    ),

    // Advanced Sanskrit Stories
    Story(
      id: 'san_adv_1',
      title: 'सुभाषितानि',
      titleTranslation: 'Wise Sayings',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Classical Sanskrit subhashitas',
      sentences: [
        'विद्या ददाति विनयं विनयाद्याति पात्रताम्',
        'पात्रत्वाद्धनमाप्नोति धनाद्धर्मं ततः सुखम्',
        'उद्यमेन हि सिध्यन्ति कार्याणि न मनोरथैः',
        'न हि सुप्तस्य सिंहस्य प्रविशन्ति मुखे मृगाः',
      ],
    ),
    Story(
      id: 'san_adv_2',
      title: 'गीतायाः श्लोकाः',
      titleTranslation: 'Verses from Gita',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous verses from Bhagavad Gita',
      sentences: [
        'कर्मण्येवाधिकारस्ते मा फलेषु कदाचन',
        'योगस्थः कुरु कर्माणि सङ्गं त्यक्त्वा धनञ्जय',
        'समत्वं योग उच्यते',
      ],
    ),
    Story(
      id: 'san_adv_3',
      title: 'पञ्चतन्त्रम्',
      titleTranslation: 'From Panchatantra',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Classic wisdom from Panchatantra',
      sentences: [
        'मित्रभेदः पञ्चतन्त्रस्य प्रथमं तन्त्रम्',
        'अनेन कथाभिः नीतिः शिक्ष्यते',
        'सुहृद्भेदः शत्रुणा कर्तव्यः',
        'विश्वासघातेन महती हानिः भवति',
        'बुद्धिमता सर्वं साध्यम्',
      ],
    ),
    Story(
      id: 'san_adv_4',
      title: 'रामायणस्य कथा',
      titleTranslation: 'Story from Ramayana',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Episode from the great epic',
      sentences: [
        'श्रीरामचन्द्रः अयोध्यायाः राजपुत्रः आसीत्',
        'सः सीतया सह वनं गतवान्',
        'चतुर्दश वर्षाणि वनवासं कृतवान्',
        'रावणः सीतां हृतवान्',
        'रामः लक्ष्मणेन सह रावणं जितवान्',
        'धर्मस्य सत्यस्य च विजयः सदा भवति',
      ],
    ),
    Story(
      id: 'san_adv_5',
      title: 'प्रकृतेः महत्त्वम्',
      titleTranslation: 'Glory of Nature',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Philosophical reflection on nature',
      sentences: [
        'प्रकृतिः सर्वस्य जीवस्य आधारः अस्ति',
        'वृक्षाः प्राणवायुं ददति यत् जीवनाय आवश्यकम्',
        'नद्यः जलेन पृथ्वीं सिञ्चन्ति',
        'सूर्यः प्रकाशेन उष्णतया च सर्वान् पोषयति',
        'वयं प्रकृतेः रक्षणं कर्तुं प्रतिज्ञाबद्धाः भवेम',
      ],
    ),
    Story(
      id: 'san_adv_6',
      title: 'योगसूत्राणि',
      titleTranslation: 'Yoga Sutras',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Ancient wisdom on yoga',
      sentences: [
        'योगश्चित्तवृत्तिनिरोधः',
        'अभ्यासवैराग्याभ्यां तन्निरोधः',
        'तत्र स्थितौ यत्नोऽभ्यासः',
        'स तु दीर्घकालनैरन्तर्यसत्कारासेवितो दृढभूमिः',
      ],
    ),
  ];

  static const List<Story> hindiStories = [
    // Beginner Hindi Stories
    Story(
      id: 'hin_beginner_1',
      title: 'सरल वाक्य',
      titleTranslation: 'Simple Sentences',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Basic Hindi sentences',
      sentences: [
        'मैं जाता हूँ',
        'वह पढ़ता है',
        'वह खाती है',
        'बच्चा खेलता है',
      ],
    ),
    Story(
      id: 'hin_beginner_2',
      title: 'मेरा स्कूल',
      titleTranslation: 'My School',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'About my school',
      sentences: [
        'मैं स्कूल जाता हूँ',
        'शिक्षक पढ़ाते हैं',
        'बच्चे पढ़ते हैं',
        'स्कूल अच्छा है',
      ],
    ),
    Story(
      id: 'hin_beginner_3',
      title: 'रंग',
      titleTranslation: 'Colors',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Names of colors',
      sentences: [
        'यह लाल है',
        'यह नीला है',
        'यह पीला है',
        'रंग सुंदर हैं',
      ],
    ),
    Story(
      id: 'hin_beginner_4',
      title: 'मेरा परिवार',
      titleTranslation: 'My Family',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Introduction to family members',
      sentences: [
        'यह मेरे पिताजी हैं',
        'यह मेरी माताजी हैं',
        'यह मेरा भाई है',
        'हम साथ में रहते हैं',
      ],
    ),
    Story(
      id: 'hin_beginner_5',
      title: 'जानवर',
      titleTranslation: 'Animals',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple animal names',
      sentences: [
        'यह हाथी है',
        'यह घोड़ा है',
        'यह कुत्ता है',
        'सभी जानवर सुंदर हैं',
      ],
    ),
    Story(
      id: 'hin_beginner_6',
      title: 'पेड़',
      titleTranslation: 'Trees',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'About trees and nature',
      sentences: [
        'पेड़ बड़ा है',
        'पत्ते हरे हैं',
        'फूल सुंदर हैं',
        'छाया ठंडी है',
      ],
    ),
    Story(
      id: 'hin_beginner_7',
      title: 'फल',
      titleTranslation: 'Fruits',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Common fruits',
      sentences: [
        'यह आम है',
        'यह केला है',
        'यह संतरा है',
        'फल मीठे हैं',
      ],
    ),

    // Intermediate Hindi Stories
    Story(
      id: 'hin_inter_1',
      title: 'प्यासा कौआ',
      titleTranslation: 'The Thirsty Crow',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Classic story of the clever crow',
      sentences: [
        'एक कौआ बहुत प्यासा था',
        'वह पानी की तलाश में था',
        'उसने एक घड़ा देखा',
        'घड़े में थोड़ा पानी था',
        'कौए ने कंकड़ डाले',
        'पानी ऊपर आ गया',
        'कौए ने पानी पी लिया',
      ],
    ),
    Story(
      id: 'hin_inter_2',
      title: 'शेर और चूहा',
      titleTranslation: 'The Lion and the Mouse',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Story of unlikely friendship',
      sentences: [
        'एक शेर जंगल में रहता था',
        'एक दिन वह सो रहा था',
        'एक चूहा उसके ऊपर से गुज़रा',
        'शेर को गुस्सा आ गया',
        'चूहे ने माफ़ी माँगी',
        'शेर ने उसे छोड़ दिया',
      ],
    ),
    Story(
      id: 'hin_inter_3',
      title: 'बंदर और मगरमच्छ',
      titleTranslation: 'The Monkey and the Crocodile',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Story of wit and friendship',
      sentences: [
        'एक बंदर पेड़ पर रहता था',
        'वह रोज़ मीठे फल खाता था',
        'नदी में एक मगरमच्छ रहता था',
        'बंदर उसे फल देता था',
        'वे दोनों मित्र बन गए',
        'एक दिन मगरमच्छ ने धोखा दिया',
        'बंदर ने अपनी बुद्धि से बच गया',
      ],
    ),
    Story(
      id: 'hin_inter_4',
      title: 'मौसम',
      titleTranslation: 'The Seasons',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Description of seasons',
      sentences: [
        'वसंत में फूल खिलते हैं',
        'गर्मी में धूप तेज़ होती है',
        'बरसात में पानी बरसता है',
        'शरद में आसमान साफ होता है',
        'सर्दी में ठंड पड़ती है',
        'सभी मौसम सुंदर होते हैं',
      ],
    ),
    Story(
      id: 'hin_inter_5',
      title: 'मेरी दिनचर्या',
      titleTranslation: 'My Daily Routine',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Daily activities',
      sentences: [
        'मैं सुबह छह बजे उठता हूँ',
        'नहा धोकर पूजा करता हूँ',
        'फिर मैं स्कूल जाता हूँ',
        'दिन में मैं होमवर्क करता हूँ',
        'शाम को खेलता हूँ',
        'रात को खाना खाकर सो जाता हूँ',
      ],
    ),
    Story(
      id: 'hin_inter_6',
      title: 'दिवाली',
      titleTranslation: 'Diwali Festival',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Festival of lights',
      sentences: [
        'दिवाली रोशनी का त्योहार है',
        'हम घर साफ करते हैं',
        'हर जगह दीये जलते हैं',
        'बच्चे पटाखे चलाते हैं',
        'हम मिठाई खाते हैं',
        'सभी लोग खुशी से त्योहार मनाते हैं',
      ],
    ),
    Story(
      id: 'hin_inter_7',
      title: 'चींटी और टिड्डा',
      titleTranslation: 'The Ant and the Grasshopper',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Story about hard work',
      sentences: [
        'गर्मियों में चींटी मेहनत करती थी',
        'वह अनाज इकट्ठा करती थी',
        'टिड्डा केवल गाता रहता था',
        'सर्दियों में चींटी के पास खाना था',
        'टिड्डे के पास कुछ नहीं था',
        'मेहनत का फल मीठा होता है',
      ],
    ),

    // Advanced Hindi Stories
    Story(
      id: 'hin_adv_1',
      title: 'दोहे',
      titleTranslation: 'Couplets',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Classic Hindi couplets',
      sentences: [
        'रहिमन धागा प्रेम का मत तोड़ो चटकाय',
        'टूटे से फिर ना जुड़े जुड़े गाँठ पड़ जाय',
        'कबीरा खड़ा बाज़ार में माँगे सबकी खैर',
        'ना काहू से दोस्ती ना काहू से बैर',
      ],
    ),
    Story(
      id: 'hin_adv_2',
      title: 'कविता',
      titleTranslation: 'Poetry',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous Hindi poem excerpt',
      sentences: [
        'लहरों से डर कर नौका पार नहीं होती',
        'कोशिश करने वालों की हार नहीं होती',
        'नन्हीं चींटी जब दाना लेकर चलती है',
        'चढ़ती दीवारों पर सौ बार फिसलती है',
      ],
    ),
    Story(
      id: 'hin_adv_3',
      title: 'पंचतंत्र की कहानी',
      titleTranslation: 'Story from Panchatantra',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Classic wisdom from Panchatantra',
      sentences: [
        'पंचतंत्र प्राचीन ज्ञान का खज़ाना है',
        'इसमें कहानियों से नीति सिखाई जाती है',
        'मित्रों में फूट शत्रु द्वारा डाली जाती है',
        'विश्वासघात से बड़ी हानि होती है',
        'बुद्धिमान व्यक्ति सब कुछ कर सकता है',
      ],
    ),
    Story(
      id: 'hin_adv_4',
      title: 'रामायण की कथा',
      titleTranslation: 'Story from Ramayana',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Episode from the great epic',
      sentences: [
        'श्री रामचंद्र अयोध्या के राजकुमार थे',
        'वे सीता के साथ वन में गए',
        'चौदह वर्ष वनवास किया',
        'रावण ने सीता का हरण किया',
        'राम ने लक्ष्मण के साथ रावण को हराया',
        'धर्म और सत्य की हमेशा जीत होती है',
      ],
    ),
    Story(
      id: 'hin_adv_5',
      title: 'प्रकृति का महत्व',
      titleTranslation: 'Importance of Nature',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Philosophical reflection on nature',
      sentences: [
        'प्रकृति सभी जीवों का आधार है',
        'पेड़ प्राणवायु देते हैं जो जीवन के लिए ज़रूरी है',
        'नदियाँ पानी से धरती को सींचती हैं',
        'सूर्य प्रकाश और गर्मी से सबका पोषण करता है',
        'हमें प्रकृति की रक्षा करने का संकल्प लेना चाहिए',
      ],
    ),
    Story(
      id: 'hin_adv_6',
      title: 'होली का त्योहार',
      titleTranslation: 'Holi Festival',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Festival of colors',
      sentences: [
        'होली रंगों का त्योहार है',
        'यह वसंत ऋतु में मनाया जाता है',
        'लोग एक दूसरे पर रंग डालते हैं',
        'गुझिया और अन्य पकवान बनाए जाते हैं',
        'यह त्योहार बुराई पर अच्छाई की जीत का प्रतीक है',
        'सभी मिलजुल कर खुशी मनाते हैं',
      ],
    ),
    Story(
      id: 'hin_adv_7',
      title: 'तुलसीदास जी की चौपाई',
      titleTranslation: 'Couplet by Tulsidas',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous verses by Tulsidas',
      sentences: [
        'रामचरितमानस महान ग्रंथ है',
        'इसमें जीवन के गूढ़ रहस्य हैं',
        'जाके प्रिय न राम वैदेही',
        'ताके काज सहाय न कोही',
        'साधु चरित सुभचरित कपासू',
        'निरस बिसद गुनमय फल जासू',
      ],
    ),
  ];

  /// Get all stories
  static List<Story> get allStories => [...sanskritStories, ...hindiStories];

  /// Get stories by language
  static List<Story> getStoriesByLanguage(StoryLanguage language) {
    return language == StoryLanguage.sanskrit ? sanskritStories : hindiStories;
  }

  /// Get stories by difficulty
  static List<Story> getStoriesByDifficulty(StoryDifficulty difficulty) {
    return allStories.where((s) => s.difficulty == difficulty).toList();
  }

  /// Get story by ID
  static Story? getStoryById(String id) {
    return allStories.where((s) => s.id == id).firstOrNull;
  }
}
