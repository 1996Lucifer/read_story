/// Reading modes for the read-along feature
enum ReadingMode {
  /// Word-by-word mode: Tutor listens for each word sequentially
  /// User must read words in order, one at a time
  word,

  /// Sentence mode: User can read words in any order
  /// All words are recognized simultaneously (Google Read Story style)
  sentence,

  /// Fluent mode (Beta): Like sentence mode but allows skipping words
  /// and "catching up" to the user's current position more aggressively
  fluent,
}

extension ReadingModeExtension on ReadingMode {
  String get displayName {
    switch (this) {
      case ReadingMode.word:
        return 'Word Mode';
      case ReadingMode.sentence:
        return 'Sentence Mode';
      case ReadingMode.fluent:
        return 'Fluent Mode (Beta)';
    }
  }

  String get description {
    switch (this) {
      case ReadingMode.word:
        return 'Listen to each word one by one';
      case ReadingMode.sentence:
        return 'Read words in any order';
      case ReadingMode.fluent:
        return 'Relaxed matching for fluent readers';
    }
  }

  String get hindiName {
    switch (this) {
      case ReadingMode.word:
        return 'शब्द मोड';
      case ReadingMode.sentence:
        return 'वाक्य मोड';
      case ReadingMode.fluent:
        return 'धाराप्रवाह मोड (बीटा)';
    }
  }

  String get hindiDescription {
    switch (this) {
      case ReadingMode.word:
        return 'एक-एक शब्द सुनें';
      case ReadingMode.sentence:
        return 'किसी भी क्रम में शब्द पढ़ें';
      case ReadingMode.fluent:
        return 'धाराप्रवाह पाठकों के लिए (Beta)';
    }
  }
}
