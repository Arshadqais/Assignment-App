part of '../main.dart';

class CodeSuggestions extends StatelessWidget {
  const CodeSuggestions({
    super.key,
    required this.language,
    required this.controller,
    required this.editorFocus,
  });

  final String language;
  final TextEditingController controller;
  final FocusNode editorFocus;

  static final _prefix = RegExp(r'[a-zA-Z_]\w*$');
  static final _suffix = RegExp(r'^\w*');
  static const _loops = ['for', 'while', 'if', 'else', 'return'];
  static const _words = {
    'Python': [
      'print()',
      ..._loops,
      'def',
      'import',
      'range()',
      'len()',
      'input()',
    ],
    'Dart': ['print()', ..._loops, 'final', 'var', 'void', 'import'],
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

  static bool _isTypo(String typed, String keyword) {
    if (typed.length < 3 || keyword.length < 4 || typed == keyword) {
      return false;
    }
    if ((typed.length - keyword.length).abs() > 1) return false;

    final shorter = typed.length <= keyword.length ? typed : keyword;
    final longer = typed.length <= keyword.length ? keyword : typed;
    var index = 0;
    while (index < shorter.length && shorter[index] == longer[index]) {
      index++;
    }
    if (shorter.length < longer.length) {
      return shorter.substring(index) == longer.substring(index + 1);
    }
    if (shorter.substring(index + 1) == longer.substring(index + 1)) {
      return true;
    }
    return index + 1 < shorter.length &&
        shorter[index] == longer[index + 1] &&
        shorter[index + 1] == longer[index] &&
        shorter.substring(index + 2) == longer.substring(index + 2);
  }

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) {
      final caret = value.selection.baseOffset;
      if (!value.selection.isCollapsed ||
          caret < 0 ||
          caret > value.text.length ||
          !value.composing.isCollapsed) {
        return const SizedBox.shrink();
      }
      final match = _prefix.firstMatch(value.text.substring(0, caret));
      if (match == null) return const SizedBox.shrink();
      final prefix = match[0]!.toLowerCase();
      final words = _words[language] ?? const <String>[];
      final suggestions = words
          .where(
            (word) =>
                word.toLowerCase().startsWith(prefix) &&
                word.toLowerCase() != prefix,
          )
          .toList();
      final suffix = _suffix.firstMatch(value.text.substring(caret))!.end;
      final end = caret + suffix;
      final correction = <String>[];
      if (suffix == 0 && suggestions.isEmpty && !words.contains(prefix)) {
        correction.addAll(
          words.where((word) {
            final keyword = word.toLowerCase().split('(').first;
            return _prefix.stringMatch(keyword) == keyword &&
                _isTypo(prefix, keyword);
          }),
        );
      }
      final autoCorrect = correction.length == 1;
      if (autoCorrect) suggestions.add(correction.single);
      if (suggestions.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final word in suggestions)
              ActionChip(
                label: Text(
                  autoCorrect ? 'Auto-correct: $word' : word,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
                onPressed: () {
                  final existingCall =
                      word.endsWith('()') && value.text.startsWith('(', end);
                  final insertion = existingCall
                      ? word.substring(0, word.length - 2)
                      : word;
                  final cursor =
                      match.start +
                      insertion.length -
                      (insertion.endsWith('()') ? 1 : 0);
                  controller.value = TextEditingValue(
                    text: value.text.replaceRange(match.start, end, insertion),
                    selection: TextSelection.collapsed(offset: cursor),
                  );
                  editorFocus.requestFocus();
                },
              ),
          ],
        ),
      );
    },
  );
}
