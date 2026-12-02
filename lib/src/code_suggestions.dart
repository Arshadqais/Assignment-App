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
      final suggestions = (_words[language] ?? const <String>[]).where(
        (word) =>
            word.toLowerCase().startsWith(prefix) &&
            word.toLowerCase() != prefix,
      );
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
                  word,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
                onPressed: () {
                  final suffix = _suffix
                      .firstMatch(value.text.substring(caret))!
                      .end;
                  final end = caret + suffix;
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
