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
    // Beginner Sanskrit Shloks - Simple verses with basic vocabulary
    Story(
      id: 'san_beginner_1',
      title: 'सरल श्लोकाः',
      titleTranslation: 'Simple Verses',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Very simple Sanskrit verses for absolute beginners',
      sentences: [
        'सत्यं वद',
        'धर्मं चर',
        'मातृ देवो भव',
        'पितृ देवो भव',
      ],
    ),
    Story(
      id: 'san_beginner_2',
      title: 'विद्या श्लोकः',
      titleTranslation: 'Verse on Knowledge',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about the importance of knowledge',
      sentences: [
        'विद्या धनम्',
        'विद्या बलम्',
        'विद्या गुरुः',
        'विद्या सर्वस्वम्',
      ],
    ),
    Story(
      id: 'san_beginner_3',
      title: 'प्रार्थना श्लोकः',
      titleTranslation: 'Prayer Verse',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple prayer for beginners',
      sentences: [
        'ॐ शान्तिः शान्तिः शान्तिः',
        'सर्वे भवन्तु सुखिनः',
        'सर्वे सन्तु निरामयाः',
        'सर्वे भद्राणि पश्यन्तु',
      ],
    ),
    Story(
      id: 'san_beginner_4',
      title: 'गुरु श्लोकः',
      titleTranslation: 'Verse on Teacher',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse honoring the teacher',
      sentences: [
        'गुरुर्ब्रह्मा',
        'गुरुर्विष्णुः',
        'गुरुर्देवो महेश्वरः',
        'गुरुः साक्षात् परब्रह्म',
      ],
    ),
    Story(
      id: 'san_beginner_5',
      title: 'सुभाषितम्',
      titleTranslation: 'Good Saying',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple subhashita about good conduct',
      sentences: [
        'सत्यं ब्रूयात्',
        'प्रियं ब्रूयात्',
        'न ब्रूयात् सत्यम् अप्रियम्',
        'एतत् धर्मः सनातनः',
      ],
    ),
    Story(
      id: 'san_beginner_6',
      title: 'कर्म श्लोकः',
      titleTranslation: 'Verse on Action',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about doing good deeds',
      sentences: [
        'उद्यमेन हि सिध्यन्ति',
        'कार्याणि न मनोरथैः',
        'न हि सुप्तस्य सिंहस्य',
        'प्रविशन्ति मुखे मृगाः',
      ],
    ),
    Story(
      id: 'san_beginner_7',
      title: 'मित्रता श्लोकः',
      titleTranslation: 'Verse on Friendship',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about friendship',
      sentences: [
        'मित्रं धर्मसाधनम्',
        'मित्रं प्रीतिवर्धनम्',
        'मित्रं दुःखनिवारणम्',
        'मित्रं सुखप्रदायकम्',
      ],
    ),
    Story(
      id: 'san_beginner_8',
      title: 'समय श्लोकः',
      titleTranslation: 'Verse on Time',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about the value of time',
      sentences: [
        'कालः पचति भूतानि',
        'कालः संहरते प्रजाः',
        'कालः सुप्तेषु जागर्ति',
        'कालो हि दुरतिक्रमः',
      ],
    ),

    // Intermediate Sanskrit Shloks - Famous subhashitas and verses
    Story(
      id: 'san_inter_1',
      title: 'विद्या सुभाषितम्',
      titleTranslation: 'Verse on Knowledge',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous subhashita about knowledge and humility',
      sentences: [
        'विद्या ददाति विनयम्',
        'विनयाद् याति पात्रताम्',
        'पात्रत्वात् धनम् आप्नोति',
        'धनात् धर्मं ततः सुखम्',
      ],
    ),
    Story(
      id: 'san_inter_2',
      title: 'सत्संगति सुभाषितम्',
      titleTranslation: 'Verse on Good Company',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Subhashita about the importance of good company',
      sentences: [
        'संगतिः संजायते कामः',
        'कामात् क्रोधोऽभिजायते',
        'क्रोधाद् भवति संमोहः',
        'संमोहात् स्मृतिविभ्रमः',
      ],
    ),
    Story(
      id: 'san_inter_3',
      title: 'समय सुभाषितम्',
      titleTranslation: 'Verse on Time Management',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Subhashita about the value of time',
      sentences: [
        'काल: पचति भूतानि',
        'काल: संहरते प्रजा:',
        'काल: सुप्तेषु जागर्ति',
        'काल: सर्वेषु वर्तते',
      ],
    ),
    Story(
      id: 'san_inter_4',
      title: 'धर्म सुभाषितम्',
      titleTranslation: 'Verse on Righteousness',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Subhashita about dharma and duty',
      sentences: [
        'आचारः प्रथमो धर्मः',
        'धर्मो रक्षति रक्षितः',
        'तस्माद् धर्मं न हातव्यम्',
        'धर्मेण हीनाः पशुभिः समानाः',
      ],
    ),
    Story(
      id: 'san_inter_5',
      title: 'मित्रता सुभाषितम्',
      titleTranslation: 'Verse on Friendship',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Subhashita about true friendship',
      sentences: [
        'आपदि मित्रं जानीयात्',
        'कार्ये मित्रं परीक्षयेत्',
        'विपत्तौ च महामित्रम्',
        'सुखे सर्वे मित्राणि भवन्ति',
      ],
    ),
    Story(
      id: 'san_inter_6',
      title: 'दान सुभाषितम्',
      titleTranslation: 'Verse on Charity',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Subhashita about giving and charity',
      sentences: [
        'दानं भोगो नाशः',
        'तिस्रो गतयो भवन्ति',
        'यद् दत्तं तद् भुक्तम्',
        'यत् न दत्तं तत् नष्टम्',
      ],
    ),
    Story(
      id: 'san_inter_7',
      title: 'बुद्धि सुभाषितम्',
      titleTranslation: 'Verse on Intelligence',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Subhashita about wisdom and intelligence',
      sentences: [
        'बुद्धिर्यस्य बलं तस्य',
        'निर्बुद्धेस्तु कुतो बलम्',
        'वने सिंहो मदोन्मत्तः',
        'शशकेन निपातितः',
      ],
    ),
    Story(
      id: 'san_inter_8',
      title: 'परोपकार सुभाषितम्',
      titleTranslation: 'Verse on Helping Others',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.intermediate,
      description: 'Subhashita about selfless service',
      sentences: [
        'परोपकाराय फलन्ति वृक्षाः',
        'परोपकाराय दुहन्ति गावः',
        'परोपकाराय वहन्ति नद्यः',
        'परोपकाराय इदं शरीरम्',
      ],
    ),

    // Advanced Sanskrit Shloks - Classical verses from scriptures
    Story(
      id: 'san_adv_1',
      title: 'गीता श्लोकः - कर्मयोगः',
      titleTranslation: 'Bhagavad Gita - Karma Yoga',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous verse from Bhagavad Gita on action without attachment',
      sentences: [
        'कर्मण्येवाधिकारस्ते',
        'मा फलेषु कदाचन',
        'मा कर्मफलहेतुर्भूः',
        'मा ते सङ्गोऽस्त्वकर्मणि',
      ],
    ),
    Story(
      id: 'san_adv_2',
      title: 'गीता श्लोकः - समत्वम्',
      titleTranslation: 'Bhagavad Gita - Equanimity',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Verse on maintaining equanimity in all situations',
      sentences: [
        'योगस्थः कुरु कर्माणि',
        'सङ्गं त्यक्त्वा धनञ्जय',
        'सिद्ध्यसिद्ध्योः समो भूत्वा',
        'समत्वं योग उच्यते',
      ],
    ),
    Story(
      id: 'san_adv_3',
      title: 'ईशावास्योपनिषद्',
      titleTranslation: 'Isha Upanishad',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Opening verse of Isha Upanishad',
      sentences: [
        'ईशावास्यमिदं सर्वम्',
        'यत्किञ्च जगत्यां जगत्',
        'तेन त्यक्तेन भुञ्जीथाः',
        'मा गृधः कस्यस्विद्धनम्',
      ],
    ),
    Story(
      id: 'san_adv_4',
      title: 'मुण्डकोपनिषद्',
      titleTranslation: 'Mundaka Upanishad',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Verse about two birds on the tree of life',
      sentences: [
        'द्वा सुपर्णा सयुजा सखाया',
        'समानं वृक्षं परिषस्वजाते',
        'तयोरन्यः पिप्पलं स्वाद्वत्त्यनश्नन्नन्यो अभिचाकशीति',
      ],
    ),
    Story(
      id: 'san_adv_5',
      title: 'योगसूत्रम्',
      titleTranslation: 'Yoga Sutras of Patanjali',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Definition of yoga from Patanjali',
      sentences: [
        'योगश्चित्तवृत्तिनिरोधः',
        'तदा द्रष्टुः स्वरूपेऽवस्थानम्',
        'वृत्तिसारूप्यमितरत्र',
        'अभ्यासवैराग्याभ्यां तन्निरोधः',
      ],
    ),
    Story(
      id: 'san_adv_6',
      title: 'गीता श्लोकः - ज्ञानम्',
      titleTranslation: 'Bhagavad Gita - Knowledge',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Verse about the purifying power of knowledge',
      sentences: [
        'न हि ज्ञानेन सदृशम्',
        'पवित्रमिह विद्यते',
        'तत्स्वयं योगसंसिद्धः',
        'कालेनात्मनि विन्दति',
      ],
    ),
    Story(
      id: 'san_adv_7',
      title: 'कठोपनिषद्',
      titleTranslation: 'Katha Upanishad',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Verse about the eternal Self',
      sentences: [
        'न जायते म्रियते वा कदाचित्',
        'नायं भूत्वा भविता वा न भूयः',
        'अजो नित्यः शाश्वतोऽयं पुराणः',
        'न हन्यते हन्यमाने शरीरे',
      ],
    ),
    Story(
      id: 'san_adv_8',
      title: 'गीता श्लोकः - भक्तियोगः',
      titleTranslation: 'Bhagavad Gita - Devotion',
      language: StoryLanguage.sanskrit,
      difficulty: StoryDifficulty.advanced,
      description: 'Verse on the path of devotion',
      sentences: [
        'मन्मना भव मद्भक्तो',
        'मद्याजी मां नमस्कुरु',
        'मामेवैष्यसि युक्त्वैवम्',
        'आत्मानं मत्परायणः',
      ],
    ),
  ];

  static const List<Story> hindiStories = [
    // Beginner Hindi Shloks - Simple dohe and couplets
    Story(
      id: 'hin_beginner_1',
      title: 'सरल दोहे',
      titleTranslation: 'Simple Couplets',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Very simple Hindi couplets for beginners',
      sentences: [
        'पढ़ो बेटा पढ़ो',
        'विद्या धन है सबसे बड़ा',
        'सच बोलो सदा',
        'झूठ न बोलो कभी',
      ],
    ),
    Story(
      id: 'hin_beginner_2',
      title: 'विद्या का दोहा',
      titleTranslation: 'Verse on Education',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about the importance of education',
      sentences: [
        'विद्या है धन सबसे बड़ा',
        'कोई चोर न ले सकता',
        'माता पिता की सेवा करो',
        'गुरु का सम्मान करो',
      ],
    ),
    Story(
      id: 'hin_beginner_3',
      title: 'सत्य का दोहा',
      titleTranslation: 'Verse on Truth',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about speaking truth',
      sentences: [
        'सच्चाई सबसे बड़ी',
        'झूठ से बड़ा कोई पाप नहीं',
        'सत्य की जीत होती है',
        'असत्य की हार होती है',
      ],
    ),
    Story(
      id: 'hin_beginner_4',
      title: 'मेहनत का दोहा',
      titleTranslation: 'Verse on Hard Work',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about the value of hard work',
      sentences: [
        'मेहनत का फल मीठा',
        'आलस्य से दूर रहो',
        'परिश्रम करने वाला',
        'सफल होता है',
      ],
    ),
    Story(
      id: 'hin_beginner_5',
      title: 'मित्रता का दोहा',
      titleTranslation: 'Verse on Friendship',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about friendship',
      sentences: [
        'सच्चा मित्र अनमोल है',
        'मुसीबत में साथ देता है',
        'अच्छे मित्र बनाओ',
        'बुरी संगत से बचो',
      ],
    ),
    Story(
      id: 'hin_beginner_6',
      title: 'समय का दोहा',
      titleTranslation: 'Verse on Time',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about the value of time',
      sentences: [
        'समय बहुत कीमती है',
        'एक बार गया तो नहीं आता',
        'समय का सदुपयोग करो',
        'सफलता मिलेगी',
      ],
    ),
    Story(
      id: 'hin_beginner_7',
      title: 'माता पिता का दोहा',
      titleTranslation: 'Verse on Parents',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about respecting parents',
      sentences: [
        'माता पिता हैं भगवान',
        'उनकी सेवा करो',
        'उनका आशीर्वाद लो',
        'जीवन सफल होगा',
      ],
    ),
    Story(
      id: 'hin_beginner_8',
      title: 'अच्छे बच्चे का दोहा',
      titleTranslation: 'Verse on Good Children',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about being a good child',
      sentences: [
        'अच्छे बच्चे बनो',
        'बड़ों का सम्मान करो',
        'छोटों से प्यार करो',
        'सबके साथ अच्छा व्यवहार करो',
      ],
    ),
    Story(
      id: 'hin_beginner_9',
      title: 'प्रकृति का दोहा',
      titleTranslation: 'Verse on Nature',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.beginner,
      description: 'Simple verse about nature',
      sentences: [
        'पेड़ पौधे लगाओ',
        'प्रकृति की रक्षा करो',
        'पानी बचाओ',
        'धरती को स्वच्छ रखो',
      ],
    ),

    // Intermediate Hindi Shloks - Famous dohe from classical poets
    Story(
      id: 'hin_inter_1',
      title: 'रहीम के दोहे - धागा',
      titleTranslation: 'Rahim\'s Couplet - Thread',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Rahim about relationships',
      sentences: [
        'रहिमन धागा प्रेम का',
        'मत तोड़ो चटकाय',
        'टूटे से फिर ना जुड़े',
        'जुड़े गाँठ पड़ जाय',
      ],
    ),
    Story(
      id: 'hin_inter_2',
      title: 'कबीर के दोहे - बुराई',
      titleTranslation: 'Kabir\'s Couplet - Evil',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Kabir about not seeing evil in others',
      sentences: [
        'बुरा जो देखन मैं चला',
        'बुरा न मिलिया कोय',
        'जो दिल खोजा आपना',
        'मुझसे बुरा न कोय',
      ],
    ),
    Story(
      id: 'hin_inter_3',
      title: 'कबीर के दोहे - माटी',
      titleTranslation: 'Kabir\'s Couplet - Clay',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Kabir about humility',
      sentences: [
        'माटी कहे कुम्हार से',
        'तू क्या रौंदे मोय',
        'एक दिन ऐसा आएगा',
        'मैं रौंदूंगी तोय',
      ],
    ),
    Story(
      id: 'hin_inter_4',
      title: 'रहीम के दोहे - पानी',
      titleTranslation: 'Rahim\'s Couplet - Water',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Rahim about the importance of water',
      sentences: [
        'रहिमन पानी राखिए',
        'बिन पानी सब सून',
        'पानी गए न ऊबरे',
        'मोती मानुष चून',
      ],
    ),
    Story(
      id: 'hin_inter_5',
      title: 'कबीर के दोहे - दोस्ती',
      titleTranslation: 'Kabir\'s Couplet - Friendship',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Kabir about friendship',
      sentences: [
        'कबीरा खड़ा बाज़ार में',
        'माँगे सबकी खैर',
        'ना काहू से दोस्ती',
        'ना काहू से बैर',
      ],
    ),
    Story(
      id: 'hin_inter_6',
      title: 'रहीम के दोहे - विपत्ति',
      titleTranslation: 'Rahim\'s Couplet - Adversity',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Rahim about facing difficulties',
      sentences: [
        'रहिमन विपदा हू भली',
        'जो थोड़े दिन होय',
        'हित अनहित या जगत में',
        'जान परत सब कोय',
      ],
    ),
    Story(
      id: 'hin_inter_7',
      title: 'कबीर के दोहे - गुरु',
      titleTranslation: 'Kabir\'s Couplet - Teacher',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Kabir about the importance of guru',
      sentences: [
        'गुरु गोविंद दोऊ खड़े',
        'काके लागूं पाँय',
        'बलिहारी गुरु आपने',
        'गोविंद दियो बताय',
      ],
    ),
    Story(
      id: 'hin_inter_8',
      title: 'रहीम के दोहे - दान',
      titleTranslation: 'Rahim\'s Couplet - Charity',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.intermediate,
      description: 'Famous doha by Rahim about giving',
      sentences: [
        'देनहार कोई और है',
        'भेजत सो दिन रैन',
        'लोग भरम हम पर करें',
        'याते नीचा नैन',
      ],
    ),

    // Advanced Hindi Shloks - Classical poetry from great poets
    Story(
      id: 'hin_adv_1',
      title: 'तुलसीदास - राम चरित मानस',
      titleTranslation: 'Tulsidas - Ramcharitmanas',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous chaupai from Ramcharitmanas',
      sentences: [
        'जाके प्रिय न राम वैदेही',
        'ताके काज सहाय न कोही',
        'साधु चरित सुभचरित कपासू',
        'निरस बिसद गुनमय फल जासू',
      ],
    ),
    Story(
      id: 'hin_adv_2',
      title: 'तुलसीदास - हनुमान चालीसा',
      titleTranslation: 'Tulsidas - Hanuman Chalisa',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Opening verse of Hanuman Chalisa',
      sentences: [
        'श्रीगुरु चरन सरोज रज',
        'निजमन मुकुर सुधारि',
        'बरनउं रघुबर बिमल जसु',
        'जो दायक फल चारि',
      ],
    ),
    Story(
      id: 'hin_adv_3',
      title: 'सूरदास - भ्रमरगीत',
      titleTranslation: 'Surdas - Bhramargeet',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous verse from Surdas',
      sentences: [
        'मैया मोरी मैं नहीं माखन खायो',
        'भोर भयो गैयन के पाछे',
        'मधुबन मोहि पठायो',
        'चारि पहर बंसीबट भटकत',
      ],
    ),
    Story(
      id: 'hin_adv_4',
      title: 'मीराबाई - भजन',
      titleTranslation: 'Mirabai - Devotional Song',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous bhajan by Mirabai',
      sentences: [
        'पायो जी मैंने राम रतन धन पायो',
        'वस्तु अमोलक दी मेरे सतगुरु',
        'किरपा कर अपनायो',
        'जनम जनम की पूंजी पाई',
      ],
    ),
    Story(
      id: 'hin_adv_5',
      title: 'बिहारी - सतसई',
      titleTranslation: 'Bihari - Satsai',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous doha from Bihari Satsai',
      sentences: [
        'मेरी भव बाधा हरौ',
        'राधा नागरि सोय',
        'जा तन की झाईं परे',
        'स्याम हरित दुति होय',
      ],
    ),
    Story(
      id: 'hin_adv_6',
      title: 'रसखान - सवैया',
      titleTranslation: 'Raskhan - Savaiya',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Famous savaiya by Raskhan',
      sentences: [
        'मानुष हों तो वही रसखानि',
        'बसौं मिलि गोकुल गाँव के ग्वारन',
        'जो पसु हों तो कहा बस मेरो',
        'चरौं नित नंद की धेनु मँझारन',
      ],
    ),
    Story(
      id: 'hin_adv_7',
      title: 'कबीर - साखी',
      titleTranslation: 'Kabir - Sakhi',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Profound sakhi by Kabir',
      sentences: [
        'पोथी पढ़ि पढ़ि जग मुआ',
        'पंडित भया न कोय',
        'ढाई आखर प्रेम का',
        'पढ़े सो पंडित होय',
      ],
    ),
    Story(
      id: 'hin_adv_8',
      title: 'तुलसीदास - विनय पत्रिका',
      titleTranslation: 'Tulsidas - Vinay Patrika',
      language: StoryLanguage.hindi,
      difficulty: StoryDifficulty.advanced,
      description: 'Verse from Vinay Patrika',
      sentences: [
        'राम सो बड़ो है कौन',
        'मो सो कौन छोटो',
        'राम सो खरो है कौन',
        'मो सो कौन खोटो',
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
