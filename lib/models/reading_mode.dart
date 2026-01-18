/// Reading modes for the read-along feature
enum ReadingMode {
  /// Word-by-word mode: Tutor listens for each word sequentially
  /// User must read words in order, one at a time
  word,

  /// Sentence mode: User can read words in any order
  /// All words are recognized simultaneously (Google Read Story style)
  sentence,
}

extension ReadingModeExtension on ReadingMode {
  String get displayName {
    switch (this) {
      case ReadingMode.word:
        return 'Word Mode';
      case ReadingMode.sentence:
        return 'Sentence Mode';
    }
  }

  String get description {
    switch (this) {
      case ReadingMode.word:
        return 'Listen to each word one by one';
      case ReadingMode.sentence:
        return 'Read words in any order';
    }
  }

  String get hindiName {
    switch (this) {
      case ReadingMode.word:
        return 'शब्द मोड';
      case ReadingMode.sentence:
        return 'वाक्य मोड';
    }
  }

  String get hindiDescription {
    switch (this) {
      case ReadingMode.word:
        return 'एक-एक शब्द सुनें';
      case ReadingMode.sentence:
        return 'किसी भी क्रम में शब्द पढ़ें';
    }
  }
}
