import 'package:test/test.dart';

import 'package:dictation_notes/utils/spoken_punctuation_parser.dart';

void main() {
  group('SpokenPunctuationParser', () {
    test('converts spoken punctuation into marks', () {
      final String result = SpokenPunctuationParser.format(
        'hello world full stop how are you question mark',
        isFinal: true,
      );
      expect(result, 'Hello world. How are you?');
    });

    test('creates paragraphs from spoken commands', () {
      final String result = SpokenPunctuationParser.format(
        'first point new paragraph second point',
        isFinal: true,
      );
      expect(result, contains('First point'));
      expect(result, contains('\n\n'));
      expect(result, contains('Second point'));
    });

    test('cleans spacing around commas and brackets', () {
      final String result = SpokenPunctuationParser.format(
        'the result comma open bracket carefully close bracket was clear',
        isFinal: true,
      );
      expect(result, 'The result, (carefully) was clear');
    });

    test('capitalizes the pronoun i and sentence starts', () {
      final String result = SpokenPunctuationParser.format(
        'i said this full stop i meant that full stop',
        isFinal: true,
      );
      expect(result, 'I said this. I meant that.');
    });

    test('returns an empty string for blank input', () {
      expect(SpokenPunctuationParser.format('   '), '');
    });

    test('does not replace punctuation words inside other words', () {
      final String result = SpokenPunctuationParser.format(
        'this periodic table is useful',
        isFinal: true,
      );
      expect(result, 'This periodic table is useful');
    });
  });
}
