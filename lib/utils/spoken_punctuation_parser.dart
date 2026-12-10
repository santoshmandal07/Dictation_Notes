class SpokenPunctuationParser {
  const SpokenPunctuationParser._();

  static const String _period = '\uE001';
  static const String _comma = '\uE002';
  static const String _question = '\uE003';
  static const String _exclamation = '\uE004';
  static const String _colon = '\uE005';
  static const String _semicolon = '\uE006';
  static const String _newLine = '\uE007';
  static const String _newParagraph = '\uE008';
  static const String _openBracket = '\uE009';
  static const String _closeBracket = '\uE00A';
  static const String _openQuote = '\uE00B';
  static const String _closeQuote = '\uE00C';
  static const String _dash = '\uE00D';
  static const String _slash = '\uE00E';

  static const List<_Cue> _cues = <_Cue>[
    _Cue(<String>['new paragraph', 'next paragraph'], _newParagraph),
    _Cue(<String>['exclamation point', 'exclamation mark'], _exclamation),
    _Cue(<String>['question mark'], _question),
    _Cue(<String>['full stop', 'period'], _period),
    _Cue(<String>['new line', 'next line'], _newLine),
    _Cue(<String>['open bracket', 'open parenthesis', 'open paren'], _openBracket),
    _Cue(<String>['close bracket', 'close parenthesis', 'close paren'],
        _closeBracket),
    _Cue(<String>['open quote', 'begin quote'], _openQuote),
    _Cue(<String>['close quote', 'end quote'], _closeQuote),
    _Cue(<String>['semicolon'], _semicolon),
    _Cue(<String>['colon'], _colon),
    _Cue(<String>['comma'], _comma),
    _Cue(<String>['hyphen', 'dash'], _dash),
    _Cue(<String>['slash'], _slash),
  ];

  static final Map<String, String> _markerForPhrase = <String, String>{
    for (final _Cue cue in _cues)
      for (final String phrase in cue.phrases) phrase: cue.marker,
  };

  static final RegExp _cuePattern = _buildCuePattern();

  static RegExp _buildCuePattern() {
    final List<String> alternatives = <String>[];
    for (final _Cue cue in _cues) {
      for (final String phrase in cue.phrases) {
        alternatives.add(
          phrase.split(' ').map(RegExp.escape).join(r'\s+'),
        );
      }
    }
    alternatives.sort((String a, String b) => b.length.compareTo(a.length));
    return RegExp(
      r'\b(?:' + alternatives.join('|') + r')\b',
      caseSensitive: false,
    );
  }

  static String format(String raw, {bool isFinal = false}) {
    if (raw.trim().isEmpty) {
      return '';
    }

    String text = raw.replaceAllMapped(_cuePattern, (Match match) {
      final String phrase = match.group(0)!.toLowerCase().replaceAll(
            RegExp(r'\s+'),
            ' ',
          );
      final String? marker = _markerForPhrase[phrase];
      return marker == null ? match.group(0)! : ' $marker ';
    });

    text = text
        .replaceAll(_period, ' . ')
        .replaceAll(_comma, ' , ')
        .replaceAll(_question, ' ? ')
        .replaceAll(_exclamation, ' ! ')
        .replaceAll(_colon, ' : ')
        .replaceAll(_semicolon, ' ; ')
        .replaceAll(_newLine, '\n')
        .replaceAll(_newParagraph, '\n\n')
        .replaceAll(_openBracket, ' ( ')
        .replaceAll(_closeBracket, ' ) ')
        .replaceAll(_openQuote, ' “ ')
        .replaceAll(_closeQuote, ' ” ')
        .replaceAll(_dash, ' - ')
        .replaceAll(_slash, ' / ');

    final String normalized = _normalize(text);
    if (!isFinal) {
      return normalized;
    }
    return normalized;
  }

  static String _normalize(String input) {
    String text = input;

    text = text.replaceAll(RegExp(r'[^\S\r\n]+'), ' ');
    text = text.replaceAll(RegExp(r' *\r?\n *'), '\n');
    text = text.replaceAllMapped(
      RegExp(r'\s+([.,!?;:)])'),
      (Match match) => match.group(1)!,
    );
    text = text.replaceAllMapped(
      RegExp(r'([(\[“])\s+'),
      (Match match) => match.group(1)!,
    );
    text = text.replaceAllMapped(
      RegExp(r'\s+([)\]”])'),
      (Match match) => match.group(1)!,
    );
    text = text.replaceAllMapped(
      RegExp(r',\s*([.!?])'),
      (Match match) => match.group(1)!,
    );
    text = text.replaceAllMapped(
      RegExp(r'([.!?])\s*\1+'),
      (Match match) => match.group(1)!,
    );
    text = text.replaceAll(RegExp(r'[^\S\r\n]+'), ' ');

    final List<String> rawLines = text.split('\n');
    final List<String> lines = <String>[];
    for (final String rawLine in rawLines) {
      final String line = rawLine.trim();
      if (line.isEmpty && lines.isEmpty) {
        continue;
      }
      if (line.isEmpty && lines.isNotEmpty && lines.last.isEmpty) {
        continue;
      }
      lines.add(line);
    }
    while (lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }

    text = _capitalizeSentenceStarts(lines.join('\n'));
    text = text.replaceAll(RegExp(r'\bi\b'), 'I');
    text = text.replaceAll(RegExp(r'[^\S\r\n]+'), ' ');
    text = text.replaceAll(RegExp(r' *\r?\n *'), '\n');
    return text.trim();
  }

  static String _capitalizeSentenceStarts(String input) {
    final StringBuffer buffer = StringBuffer();
    bool capitalizeNext = true;
    for (int index = 0; index < input.length; index++) {
      final String char = input[index];
      if (capitalizeNext && RegExp(r'[A-Za-z]').hasMatch(char)) {
        buffer.write(char.toUpperCase());
        capitalizeNext = false;
        continue;
      }
      buffer.write(char);
      if (char == '.' || char == '!' || char == '?' || char == '\n') {
        capitalizeNext = true;
      } else if (char == '“') {
        capitalizeNext = true;
      }
    }
    return buffer.toString();
  }

  static List<String> splitLines(String formatted) {
    if (formatted.isEmpty) {
      return const <String>[];
    }
    return formatted.split('\n');
  }
}

class _Cue {
  const _Cue(this.phrases, this.marker);

  final List<String> phrases;
  final String marker;
}
