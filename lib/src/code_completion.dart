part of '../main.dart';

class CodeCompletion {
  const CodeCompletion(
    this.word,
    this.start,
    this.end, {
    required this.correction,
  });

  final String word;
  final int start;
  final int end;
  final bool correction;

  static final _prefix = RegExp(r'[a-zA-Z_]\w*$');
  static final _identifier = RegExp(r'^\w+');
  static final _suffix = RegExp(r'^\w*');
  static const _loops = ['for', 'while', 'if', 'else', 'return'];
  static const _words = {
    'Python': [
      'print()',
      ..._loops,
      'def',
      'import',
      'range()',
      'enumerate()',
      'sorted()',
      'str()',
      'len()',
      'input()',
    ],
    'Dart': ['print()', ..._loops, 'final', 'var', 'void', 'import', 'switch'],
    'Java': [
      'System.out.println()',
      ..._loops,
      'public',
      'class',
      'static',
      'void',
    ],
    'C#': [
      'Console.WriteLine()',
      ..._loops,
      'public',
      'class',
      'static',
      'using',
    ],
    'C++': ['std::cout', ..._loops, 'int', 'auto', 'std::vector'],
  };

  static List<CodeCompletion> forValue(
    String language,
    TextEditingValue value,
  ) {
    final caret = value.selection.baseOffset;
    if (!value.selection.isCollapsed ||
        caret <= 0 ||
        caret > value.text.length ||
        !value.composing.isCollapsed) {
      return const [];
    }
    final match = _prefix.firstMatch(value.text.substring(0, caret));
    if (match == null || match.end != caret) return const [];
    final start = match.start;
    if (start > 0 && '.:'.contains(value.text[start - 1])) return const [];
    final prefix = match[0]!;
    final end = caret + _suffix.firstMatch(value.text.substring(caret))!.end;
    final words = _words[language] ?? const <String>[];
    final completions = <CodeCompletion>[];
    final corrections = <CodeCompletion>[];
    for (final word in words) {
      final name = _identifier.firstMatch(word)![0]!;
      if (word == prefix) continue;
      if (word.toLowerCase().startsWith(prefix.toLowerCase())) {
        final option = CodeCompletion(word, start, end, correction: false);
        if (option.apply(value).text != value.text) completions.add(option);
      } else if (prefix.length >= 3 &&
          name.length >= 4 &&
          name == word.split('(').first &&
          end == caret &&
          words.every(
            (option) => _identifier.firstMatch(option)![0] != prefix,
          ) &&
          _oneEditAway(prefix.toLowerCase(), name.toLowerCase())) {
        corrections.add(CodeCompletion(word, start, end, correction: true));
      }
    }
    return completions.isEmpty && corrections.length == 1
        ? corrections
        : completions;
  }

  // One insertion, deletion, substitution, or adjacent transposition.
  static bool _oneEditAway(String typed, String expected) {
    if ((typed.length - expected.length).abs() > 1) return false;
    final (shorter, longer) = typed.length <= expected.length
        ? (typed, expected)
        : (expected, typed);
    var index = 0;
    while (index < shorter.length && shorter[index] == longer[index]) {
      index++;
    }
    if (shorter.length != longer.length) {
      return shorter.substring(index) == longer.substring(index + 1);
    }
    if (index == shorter.length) return false;
    if (shorter.substring(index + 1) == longer.substring(index + 1))
      return true;
    return index + 1 < shorter.length &&
        shorter[index] == longer[index + 1] &&
        shorter[index + 1] == longer[index] &&
        shorter.substring(index + 2) == longer.substring(index + 2);
  }

  TextEditingValue apply(TextEditingValue value) {
    final existingCall = word.endsWith('()') && value.text.startsWith('(', end);
    final insertion = existingCall ? word.substring(0, word.length - 2) : word;
    return TextEditingValue(
      text: value.text.replaceRange(start, end, insertion),
      selection: TextSelection.collapsed(
        offset: start + insertion.length - (insertion.endsWith('()') ? 1 : 0),
      ),
    );
  }
}
