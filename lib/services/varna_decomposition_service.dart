/// Service for decomposing Hindi/Sanskrit words into their constituent Varnas
/// वर्ण-विच्छेद (Varna Vichchhed) - Breaking words into fundamental sounds
///
/// Example: स्वप्न = स् + व् + अ + प् + न् + अ
class VarnaDecompositionService {
  // Singleton
  static final VarnaDecompositionService _instance =
      VarnaDecompositionService._internal();
  factory VarnaDecompositionService() => _instance;
  VarnaDecompositionService._internal();

  // ==================== UNICODE CONSTANTS ====================

  /// Halant (virama) - marks a consonant as "half" (no inherent vowel)
  static const String halant = '\u094D'; // ्

  /// Nukta - for borrowed sounds (फ़, ज़, etc.)
  static const String nukta = '\u093C'; // ़

  /// Anusvara - nasal sound
  static const String anusvara = '\u0902'; // ं

  /// Chandrabindu - nasalization
  static const String chandrabindu = '\u0901'; // ँ

  /// Visarga - aspiration
  static const String visarga = '\u0903'; // ः

  /// Inherent vowel (schwa)
  static const String schwa = 'अ';

  // ==================== CHARACTER SETS ====================

  /// Independent vowels (स्वर)
  static const List<String> vowels = [
    'अ', 'आ', 'इ', 'ई', 'उ', 'ऊ', 'ऋ', 'ॠ', 'ऌ', 'ॡ', 'ए', 'ऐ', 'ओ', 'औ'
  ];

  /// Vowel signs (matras) - dependent vowels that attach to consonants
  static const Map<String, String> matraToVowel = {
    '\u093E': 'आ', // ा
    '\u093F': 'इ', // ि
    '\u0940': 'ई', // ी
    '\u0941': 'उ', // ु
    '\u0942': 'ऊ', // ू
    '\u0943': 'ऋ', // ृ
    '\u0944': 'ॠ', // ॄ
    '\u0962': 'ऌ', // ॢ
    '\u0963': 'ॡ', // ॣ
    '\u0947': 'ए', // े
    '\u0948': 'ऐ', // ै
    '\u094B': 'ओ', // ो
    '\u094C': 'औ', // ौ
  };

  /// All matras as a set for quick lookup
  static final Set<String> matras = matraToVowel.keys.toSet();

  /// Consonants (व्यंजन) - base consonants
  static const List<String> consonants = [
    // Velars (कवर्ग)
    'क', 'ख', 'ग', 'घ', 'ङ',
    // Palatals (चवर्ग)
    'च', 'छ', 'ज', 'झ', 'ञ',
    // Retroflexes (टवर्ग)
    'ट', 'ठ', 'ड', 'ढ', 'ण',
    // Dentals (तवर्ग)
    'त', 'थ', 'द', 'ध', 'न',
    // Labials (पवर्ग)
    'प', 'फ', 'ब', 'भ', 'म',
    // Semi-vowels (अन्तःस्थ)
    'य', 'र', 'ल', 'व',
    // Sibilants (ऊष्म)
    'श', 'ष', 'स', 'ह',
  ];

  /// Consonant codepoint range for quick checking (क to ह)
  static bool isConsonant(String char) {
    if (char.isEmpty) return false;
    final code = char.codeUnitAt(0);
    // Devanagari consonants range: क (0x0915) to ह (0x0939)
    return code >= 0x0915 && code <= 0x0939;
  }

  /// Check if character is an independent vowel
  static bool isVowel(String char) {
    if (char.isEmpty) return false;
    final code = char.codeUnitAt(0);
    // Devanagari vowels range: अ (0x0905) to औ (0x0914)
    return code >= 0x0905 && code <= 0x0914;
  }

  /// Check if character is a matra (dependent vowel sign)
  static bool isMatra(String char) {
    return matras.contains(char);
  }

  // ==================== DECOMPOSITION ====================

  /// Main decomposition method
  /// Takes a word and returns a list of VarnaResult objects
  List<VarnaResult> decompose(String word) {
    if (word.isEmpty) return [];

    final results = <VarnaResult>[];
    final codeUnits = word.runes.toList();

    int i = 0;
    while (i < codeUnits.length) {
      final char = String.fromCharCode(codeUnits[i]);

      // Case 1: Independent vowel
      if (isVowel(char)) {
        results.add(VarnaResult(
          varna: char,
          type: VarnaType.vowel,
          description: 'स्वर (vowel)',
        ));
        i++;
        continue;
      }

      // Case 2: Consonant
      if (isConsonant(char)) {
        // Look ahead for halant, matra, nukta, anusvara, etc.
        String consonantBase = char;
        int j = i + 1;

        // Check for nukta (borrowed sounds like फ़)
        if (j < codeUnits.length &&
            String.fromCharCode(codeUnits[j]) == nukta) {
          consonantBase += nukta;
          j++;
        }

        // Check for halant (conjunct formation)
        if (j < codeUnits.length &&
            String.fromCharCode(codeUnits[j]) == halant) {
          // Check if there's another consonant after halant
          if (j + 1 < codeUnits.length &&
              isConsonant(String.fromCharCode(codeUnits[j + 1]))) {
            // This is a half consonant (conjunct)
            results.add(VarnaResult(
              varna: '$consonantBase$halant',
              type: VarnaType.halfConsonant,
              description: 'आधा व्यंजन (half consonant)',
            ));
            i = j + 1; // Move past halant, next iteration handles next consonant
            continue;
          } else {
            // Halant at end - explicit halant consonant
            results.add(VarnaResult(
              varna: '$consonantBase$halant',
              type: VarnaType.halfConsonant,
              description: 'हलन्त व्यंजन',
            ));
            i = j + 1;
            continue;
          }
        }

        // Check for matra
        if (j < codeUnits.length) {
          final nextChar = String.fromCharCode(codeUnits[j]);
          if (isMatra(nextChar)) {
            // Consonant + matra
            // First add the half consonant
            results.add(VarnaResult(
              varna: '$consonantBase$halant',
              type: VarnaType.halfConsonant,
              description: 'व्यंजन (consonant)',
            ));
            // Then add the vowel from matra
            final vowel = matraToVowel[nextChar] ?? nextChar;
            results.add(VarnaResult(
              varna: vowel,
              type: VarnaType.vowel,
              description: 'स्वर (vowel from matra)',
            ));
            i = j + 1;

            // Check for anusvara/chandrabindu after matra
            if (i < codeUnits.length) {
              final afterMatra = String.fromCharCode(codeUnits[i]);
              if (afterMatra == anusvara) {
                results.add(const VarnaResult(
                  varna: 'ं',
                  type: VarnaType.modifier,
                  description: 'अनुस्वार (anusvara)',
                ));
                i++;
              } else if (afterMatra == chandrabindu) {
                results.add(const VarnaResult(
                  varna: 'ँ',
                  type: VarnaType.modifier,
                  description: 'चन्द्रबिन्दु (chandrabindu)',
                ));
                i++;
              } else if (afterMatra == visarga) {
                results.add(const VarnaResult(
                  varna: 'ः',
                  type: VarnaType.modifier,
                  description: 'विसर्ग (visarga)',
                ));
                i++;
              }
            }
            continue;
          }
        }

        // Plain consonant with inherent schwa
        // Add half consonant + schwa
        results.add(VarnaResult(
          varna: '$consonantBase$halant',
          type: VarnaType.halfConsonant,
          description: 'व्यंजन (consonant)',
        ));
        results.add(const VarnaResult(
          varna: schwa,
          type: VarnaType.vowel,
          description: 'अ (inherent schwa)',
        ));
        i = j;

        // Check for anusvara/visarga after consonant
        if (i < codeUnits.length) {
          final afterConsonant = String.fromCharCode(codeUnits[i]);
          if (afterConsonant == anusvara) {
            results.add(const VarnaResult(
              varna: 'ं',
              type: VarnaType.modifier,
              description: 'अनुस्वार (anusvara)',
            ));
            i++;
          } else if (afterConsonant == chandrabindu) {
            results.add(const VarnaResult(
              varna: 'ँ',
              type: VarnaType.modifier,
              description: 'चन्द्रबिन्दु (chandrabindu)',
            ));
            i++;
          } else if (afterConsonant == visarga) {
            results.add(const VarnaResult(
              varna: 'ः',
              type: VarnaType.modifier,
              description: 'विसर्ग (visarga)',
            ));
            i++;
          }
        }
        continue;
      }

      // Case 3: Anusvara, Visarga, Chandrabindu (standalone)
      if (char == anusvara) {
        results.add(const VarnaResult(
          varna: 'ं',
          type: VarnaType.modifier,
          description: 'अनुस्वार (anusvara)',
        ));
        i++;
        continue;
      }

      if (char == visarga) {
        results.add(const VarnaResult(
          varna: 'ः',
          type: VarnaType.modifier,
          description: 'विसर्ग (visarga)',
        ));
        i++;
        continue;
      }

      if (char == chandrabindu) {
        results.add(const VarnaResult(
          varna: 'ँ',
          type: VarnaType.modifier,
          description: 'चन्द्रबिन्दु (chandrabindu)',
        ));
        i++;
        continue;
      }

      // Unknown character - skip or add as-is
      i++;
    }

    return results;
  }

  /// Get formatted decomposition string
  /// Example: स्वप्न → स् + व् + अ + प् + न् + अ
  String getDecompositionString(String word) {
    final varnas = decompose(word);
    return varnas.map((v) => v.varna).join(' + ');
  }

  /// Get detailed decomposition with descriptions
  String getDetailedDecomposition(String word) {
    final varnas = decompose(word);
    final buffer = StringBuffer();
    buffer.writeln('$word का वर्ण-विच्छेद:');
    buffer.writeln(getDecompositionString(word));
    buffer.writeln();
    for (final v in varnas) {
      buffer.writeln('${v.varna} = ${v.description}');
    }
    return buffer.toString();
  }
}

/// Type of varna in decomposition
enum VarnaType {
  vowel, // स्वर - independent vowels like अ, आ, इ
  halfConsonant, // व्यंजन with halant - like क्, ख्, ग्
  modifier, // अनुस्वार (ं), विसर्ग (ः), चन्द्रबिन्दु (ँ)
}

/// Result of varna decomposition
class VarnaResult {
  final String varna;
  final VarnaType type;
  final String description;

  const VarnaResult({
    required this.varna,
    required this.type,
    required this.description,
  });

  @override
  String toString() => varna;

  /// Get color for this varna type (for UI)
  int get colorValue {
    switch (type) {
      case VarnaType.vowel:
        return 0xFF10B981; // Green for vowels
      case VarnaType.halfConsonant:
        return 0xFF8B5CF6; // Purple for consonants
      case VarnaType.modifier:
        return 0xFFF97316; // Orange for modifiers
    }
  }
}

/// Sample words for practice (with expected decompositions)
class VarnaVichchhedExamples {
  static const List<Map<String, dynamic>> words = [
    // Basic words
    {'word': 'कमल', 'meaning': 'lotus', 'level': 1},
    {'word': 'नमन', 'meaning': 'bow/salutation', 'level': 1},
    {'word': 'वन', 'meaning': 'forest', 'level': 1},
    {'word': 'जल', 'meaning': 'water', 'level': 1},
    {'word': 'फल', 'meaning': 'fruit', 'level': 1},

    // Words with matras
    {'word': 'राम', 'meaning': 'Ram', 'level': 2},
    {'word': 'सीता', 'meaning': 'Sita', 'level': 2},
    {'word': 'गीता', 'meaning': 'Gita', 'level': 2},
    {'word': 'मोहन', 'meaning': 'Mohan', 'level': 2},
    {'word': 'किताब', 'meaning': 'book', 'level': 2},

    // Words with conjuncts (संयुक्त वर्ण)
    {'word': 'स्वप्न', 'meaning': 'dream', 'level': 3},
    {'word': 'प्रेम', 'meaning': 'love', 'level': 3},
    {'word': 'क्षमा', 'meaning': 'forgiveness', 'level': 3},
    {'word': 'त्राण', 'meaning': 'protection', 'level': 3},
    {'word': 'ज्ञान', 'meaning': 'knowledge', 'level': 3},

    // Words with anusvara/visarga
    {'word': 'संगम', 'meaning': 'confluence', 'level': 3},
    {'word': 'हंस', 'meaning': 'swan', 'level': 3},
    {'word': 'दुःख', 'meaning': 'sorrow', 'level': 3},
    {'word': 'नमः', 'meaning': 'salutations', 'level': 3},

    // Complex words
    {'word': 'विद्यार्थी', 'meaning': 'student', 'level': 4},
    {'word': 'संस्कृत', 'meaning': 'Sanskrit', 'level': 4},
    {'word': 'आत्मा', 'meaning': 'soul', 'level': 4},
    {'word': 'ब्राह्मण', 'meaning': 'Brahmin', 'level': 4},
    {'word': 'क्षत्रिय', 'meaning': 'Kshatriya', 'level': 4},
  ];
}
