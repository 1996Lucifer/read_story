import 'package:flutter_test/flutter_test.dart';
import 'package:read_story/services/word_sound_scorer.dart';

double score(String word, String heard) =>
    (WordSoundScorer()..setTargets([word])).update(heard).single;

void main() {
  const pass = WordSoundScorer.passMark, correct = WordSoundScorer.correctMark;

  test('same word is a full match, with or without spaces around it', () {
    expect(score('गोपीनाथवर्यस्य', 'गोपीनाथवर्यस्य अर्धम्'), 1);
    expect(score('कार्यम्', 'अर्धम्कार्यम्समाप्तम्'), 1);
  });

  test('final म् equals anusvara', () {
    expect(score('अहम्', 'अहं'), 1);
    expect(score('अहं', 'अहम् गच्छामि'), 1);
    expect(score('सन्ति', 'संति'), 1);
  });

  test('ॄ equals ृ', () => expect(score('पितॄन्', 'पितृन्'), 1));

  test('similar sounds still count as correct', () {
    expect(score('करणीया', 'करणिया'), greaterThanOrEqualTo(correct));
    expect(score('शिवराजस्य', 'सिवराजस्य'), greaterThanOrEqualTo(correct));
    expect(score('गच्छति', 'गछति'), greaterThanOrEqualTo(pass));
  });

  test('extra words do not lower the score', () {
    expect(score('आसीत्', 'समाप्तम् आसीत् योग्येति'), 1);
  });

  test('different words do not pass', () {
    expect(score('गच्छति', 'पुस्तकम्'), lessThan(pass));
    expect(score('बालकः', 'विद्यालये'), lessThan(pass));
    expect(score('न', 'गच्छति'), lessThan(pass));
    expect(score('सः', 'गच्छति'), lessThan(pass));
  });

  test('nothing heard scores zero', () {
    expect(score('बालकः', ''), 0);
    expect(score('बालकः', '...'), 0);
  });

  test('best score is kept until reset', () {
    final s = WordSoundScorer()..setTargets(['बालकः', 'गच्छति']);
    expect(s.update('बालकः').first, 1);
    expect(s.update('अन्यत्').first, 1);
    s.reset();
    expect(s.update('अन्यत्').first, lessThan(pass));
  });

  test('only words near the cursor are scored', () {
    final words = ['रामः', 'वनम्', 'गच्छति', 'लक्ष्मणः', 'अपि', 'सीता'];
    const heard = 'रामः वनम् गच्छति लक्ष्मणः अपि सीता';
    final s = WordSoundScorer()..setTargets(words, mode: 'sentence');
    expect(s.update(heard), [1, 1, 1, 0, 0, 0]);
    s.setCurrentIndex(3);
    expect(s.update(heard), everyElement(1)); // same text, new cursor
    final f = WordSoundScorer()..setTargets(words, mode: 'fluent');
    expect(f.update(heard), everyElement(1));
  });

  test('varna practice needs the exact letter, current one only', () {
    final s = WordSoundScorer()..setTargets(['क', 'ख', 'अ', 'आ']);
    expect(s.update('ख'), [0, 0, 0, 0]);
    expect(s.update('क'), [1, 0, 0, 0]);
    s.setCurrentIndex(2);
    s.reset();
    expect(s.update('आ'), [0, 0, 0, 0]);
    expect(s.update('अ'), [0, 0, 1, 0]);
  });

  test('survives odd input', () {
    final s = WordSoundScorer()..setTargets([]);
    expect(s.update('राम'), isEmpty);
    s.setTargets(['', 'राम']);
    s.setCurrentIndex(9);
    expect(s.update('राम ' * 500), [0, 0]);
    s.setCurrentIndex(0);
    expect(s.update('abc 123 ् ़ राम ' * 500).last, 1);
  });
}
