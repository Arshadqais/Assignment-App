part of '../main.dart';

/// Displays code suggestions and forwards accepted completions to the active answer.
class CodeEditor extends StatelessWidget {
  const CodeEditor({
    super.key,
    required this.language,
    required this.controller,
    required this.editorFocus,
  });

  final String language;
  final TextEditingController controller;
  final FocusNode editorFocus;

  void accept(CodeCompletion completion) {
    controller.value = completion.apply(controller.value);
    editorFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      if (!editorFocus.hasFocus ||
          event is! KeyDownEvent ||
          event.logicalKey != LogicalKeyboardKey.tab ||
          HardwareKeyboard.instance.isShiftPressed ||
          HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isAltPressed ||
          HardwareKeyboard.instance.isMetaPressed) {
        return KeyEventResult.ignored;
      }
      final options = CodeCompletion.forValue(language, controller.value);
      if (options.isEmpty) return KeyEventResult.ignored;
      accept(options.first);
      return KeyEventResult.handled;
    },
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        field(
          '$language source',
          controller,
          lines: 9,
          code: true,
          focusNode: editorFocus,
        ),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, value, _) {
            final options = CodeCompletion.forValue(language, value);
            if (options.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Select a suggestion or press Tab to accept the first one.',
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final option in options)
                        ActionChip(
                          avatar: option.correction
                              ? const Icon(Icons.spellcheck, size: 16)
                              : null,
                          label: Text(
                            option.correction
                                ? 'Auto-correct: ${option.word}'
                                : option.word,
                            style: const TextStyle(fontFamily: 'monospace'),
                          ),
                          onPressed: () => accept(option),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ],
    ),
  );
}
