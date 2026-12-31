import 'dart:math' as math;
import 'dart:typed_data';

/// Scores how well each story word was heard. Android, iOS and web all use this
/// one implementation, so a word passes or fails the same way everywhere.
///
/// Words are compared by sound, not by letter: close pairs (short/long vowels,
/// श/ष/स, त/थ, न/ण, a missing ः ...) lose only a little, and a word-final म्
/// equals ं. Each word is matched against the best stretch of the recognised
/// text, so extra words around it cost nothing.
class WordSoundScorer {
  /// From here on the word counts as read and the cursor moves on.
  static const double passMark = 0.70;

  /// From here on the word counts as read correctly. Between [passMark] and
  /// this it was close: move on, but offer it for practice.
  static const double correctMark = 0.85;

  /// Only the newest part of the text is scored, so the work per update is
  /// bounded however long the reader keeps going.
  static const int _maxHeard = 160;

  List<Uint8List> _targets = const [];
  List<String> _letters = const [];
  Float64List _best = Float64List(0);
  bool _varnaMode = false;
  int _lookahead = 3;
  int _current = 0;

  String? _lastText;
  int _lastIndex = -1;

  final Uint8List _heard = Uint8List(_maxHeard);
  final Int32List _row = Int32List(_maxHeard + 1);

  void setTargets(List<String> words, {String mode = 'word'}) {
    _targets = [for (final w in words) encode(w)];
    _letters = [for (final w in words) _foldLetters(w)];
    // Varna practice: the targets are single letters, not words.
    _varnaMode = _letters.where((l) => l.length <= 2).length > words.length / 2;
    _lookahead = _varnaMode ? 1 : (mode == 'fluent' ? 6 : 3);
    _current = 0;
    reset();
  }

  void setCurrentIndex(int index) => _current = index;

  /// Forgets everything heard so far (retry, new sentence).
  void reset() {
    _best = Float64List(_targets.length);
    _lastText = null;
    _lastIndex = -1;
  }

  /// Best score so far for every target, after hearing [text].
  /// Returns a new list; repeated calls with unchanged text do no matching.
  List<double> update(String text) {
    if (text != _lastText || _current != _lastIndex) {
      _lastText = text;
      _lastIndex = _current;
      _score(text);
    }
    return Float64List.fromList(_best);
  }

  void _score(String text) {
    final end = math.min(_current + _lookahead, _targets.length);
    if (_current < 0 || _current >= end) return;
    final all = encode(text);
    if (all.isEmpty) return;
    final n = math.min(all.length, _maxHeard);
    _heard.setRange(0, n, all, all.length - n);

    String? heardLetters;
    for (var i = _current; i < end; i++) {
      if (_best[i] >= 1) continue;
      double s;
      if (_varnaMode && _letters[i].length <= 2) {
        heardLetters ??= _foldLetters(text);
        s = _letters[i].isNotEmpty && heardLetters.contains(_letters[i])
            ? 1
            : 0;
      } else {
        s = _match(_targets[i], n);
      }
      if (s > _best[i]) _best[i] = s;
    }
  }

  /// 1 minus (cheapest cost of turning [word] into any stretch of the heard
  /// text) / (length of the word). One reused row, integer costs.
  double _match(Uint8List word, int n) {
    final m = word.length;
    if (m == 0) return 0;
    final row = _row;
    row.fillRange(0, n + 1, 0); // the match may start anywhere
    for (var i = 0; i < m; i++) {
      final x = word[i];
      final skip = _gap[x];
      final costs = x * _size;
      var diagonal = row[0];
      var left = row[0] = diagonal + skip;
      for (var j = 1; j <= n; j++) {
        final y = _heard[j - 1];
        final up = row[j];
        var c = diagonal + _sub[costs + y];
        final del = up + skip;
        if (del < c) c = del;
        final ins = left + _gap[y];
        if (ins < c) c = ins;
        diagonal = up;
        row[j] = left = c;
      }
    }
    var best = row[0];
    for (var j = 1; j <= n; j++) {
      if (row[j] < best) best = row[j]; // ... and end anywhere
    }
    final s = 1 - best / (m * _full);
    if (s <= 0) return 0;
    // Tiny words (न, च, सः) occur inside other words by chance: near misses
    // don't count for them.
    return m <= 3 && s < correctMark ? 0 : s;
  }

  // ---------------------------------------------------------------- sounds

  static const int _size = 64;
  static const int _full = 20; // cost of a completely different sound

  // Sound codes. Vowels 1-11, ं 12, ः 13, consonants from 14.
  static const String _vowels = 'aAiIuUReEoO';
  static const int _a = 1, _nasal = 12, _visarga = 13;
  static const String _consonants = 'कखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसहळ';

  static const int _none = 0, _virama = 254;

  /// Devanagari code unit - 0x900 -> sound code. Vowel signs are flagged.
  static final Uint8List _codes = _buildCodes();
  static const int _sign = 128;

  static Uint8List _buildCodes() {
    final t = Uint8List(128);
    void put(String chars, String vowels, int flag) {
      for (var i = 0; i < chars.length; i++) {
        t[chars.codeUnitAt(i) - 0x900] =
            (_vowels.indexOf(vowels[i]) + 1) | flag;
      }
    }

    put('अआइईउऊऋॠएऐओऔऑऍ', 'aAiIuURReEoOoe', 0);
    put('\u093E\u093F\u0940\u0941\u0942\u0943\u0944\u0947\u0948\u094B\u094C\u0949\u0945',
        'AiIuURReEoOoe', _sign);
    for (var i = 0; i < _consonants.length; i++) {
      t[_consonants.codeUnitAt(i) - 0x900] = 14 + i;
    }
    // Letters with a built-in nukta (क़ ख़ ग़ ज़ ड़ ढ़ फ़ य़) sound like the plain one here.
    const plain = 'कखगजडढफय';
    for (var i = 0; i < plain.length; i++) {
      t[0x58 + i] = t[plain.codeUnitAt(i) - 0x900];
    }
    t[0x01] = t[0x02] = _nasal;
    t[0x03] = _visarga;
    t[0x4D] = _virama;
    return t;
  }

  static int _codeAt(String s, int i) {
    if (i >= s.length) return _none;
    final c = s.codeUnitAt(i) - 0x900;
    return c >= 0 && c < 128 ? _codes[c] : _none;
  }

  static bool _isConsonant(int c) => c >= 14 && c < _sign;

  /// Text as a list of sounds; spaces, punctuation and digits are dropped.
  static Uint8List encode(String s) {
    final out = Uint8List(s.length * 2);
    var n = 0;
    for (var i = 0; i < s.length; i++) {
      final c = _codeAt(s, i);
      if (c == _none || c == _virama) continue;
      if (!_isConsonant(c)) {
        out[n++] = c & ~_sign;
        continue;
      }
      var j = i + 1;
      while (j < s.length && _isIgnorable(s.codeUnitAt(j))) {
        j++; // nukta and zero-width joiners
      }
      final next = _codeAt(s, j);
      if (next == _virama) {
        final after = _codeAt(s, j + 1);
        final nasalLetter = _nasalLetters[c] == 1;
        final atWordEnd = after == _none && !_joins(s, j + 1);
        out[n++] =
            nasalLetter && (_isConsonant(after) || (c == _ma && atWordEnd))
                ? _nasal
                : c;
      } else {
        out[n++] = c;
        if (next == _none || (next & _sign) == 0) out[n++] = _a;
      }
    }
    return Uint8List.sublistView(out, 0, n);
  }

  static bool _isIgnorable(int u) => u == 0x93C || u == 0x200C || u == 0x200D;
  static bool _joins(String s, int i) =>
      i < s.length && _isIgnorable(s.codeUnitAt(i));

  static int _consonant(String c) => 14 + _consonants.indexOf(c);
  static final int _ma = _consonant('म');
  static final Uint8List _nasalLetters = () {
    final t = Uint8List(_size);
    for (final c in 'मनणङञ'.split('')) {
      t[_consonant(c)] = 1;
    }
    return t;
  }();

  /// Cost of missing or adding a sound.
  static final Uint8List _gap = () {
    final t = Uint8List(_size)..fillRange(0, _size, _full);
    t[_a] = 8;
    t[_visarga] = 8;
    t[_nasal] = 12;
    return t;
  }();

  /// Cost of hearing one sound as another, as a flat _size x _size table.
  static final Uint8List _sub = () {
    final t = Uint8List(_size * _size)..fillRange(0, _size * _size, _full);
    for (var i = 0; i < _size; i++) {
      t[i * _size + i] = 0;
    }
    int code(String c) => c == 'ं'
        ? _nasal
        : c == 'ः'
            ? _visarga
            : _vowels.contains(c)
                ? _vowels.indexOf(c) + 1
                : _consonant(c);
    void near(int cost, String pairs) {
      for (final p in pairs.split(' ')) {
        final x = code(p[0]), y = code(p[1]);
        t[x * _size + y] = t[y * _size + x] = cost;
      }
    }

    near(5, 'aA iI uU');
    near(7, 'eE oO शष सश सष नण ंन ंम ंण ंङ ंञ Ri ळल');
    near(8, 'कख गघ चछ जझ टठ डढ तथ दध पफ बभ तट दड थठ धढ बव ःह नम');
    near(12, 'कग चज टड तद पब ei ou');
    return t;
  }();

  // --------------------------------------------------------------- letters

  /// Letter form for varna practice, where one letter is the whole target.
  static String _foldLetters(String s) {
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final u = s.codeUnitAt(i);
      if (u < 0x900 || u > 0x97F) continue; // spaces, joiners, punctuation
      if (u == 0x93C || u == 0x94D || u == 0x951 || u == 0x952) continue;
      if (u >= 0x964 && u <= 0x970) continue; // danda, digits
      b.writeCharCode(_letterFold[u] ?? u);
    }
    return b.toString();
  }

  static const Map<int, int> _letterFold = {
    0x940: 0x93F, 0x942: 0x941, // long i, u -> short
    0x903: 0x939, // ः -> ह
    0x91F: 0x924, 0x921: 0x926, 0x923: 0x928, // ट ड ण -> त द न
  };
}
