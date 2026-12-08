part of '../main.dart';

/// Anchors completions to the caret in the scrolling code editor.
class CodeEditor extends StatefulWidget {
  const CodeEditor({
    super.key,
    required this.language,
    required this.controller,
    required this.editorFocus,
    this.label,
  });

  final String language;
  final TextEditingController controller;
  final FocusNode editorFocus;
  final String? label;

  @override
  State<CodeEditor> createState() => _CodeEditorState();
}

class _CodeEditorState extends State<CodeEditor> {
  final editorKey = GlobalKey();
  final stackKey = GlobalKey();
  final scroll = ScrollController();
  List<CodeCompletion> options = const [];
  Rect? anchor;
  double editorHeight = 0;
  double? editorWidth;
  bool updateScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(scheduleUpdate);
    widget.editorFocus.addListener(scheduleUpdate);
    scroll.addListener(scheduleUpdate);
    scheduleUpdate();
  }

  @override
  void didUpdateWidget(CodeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(scheduleUpdate);
      widget.controller.addListener(scheduleUpdate);
    }
    if (oldWidget.editorFocus != widget.editorFocus) {
      oldWidget.editorFocus.removeListener(scheduleUpdate);
      widget.editorFocus.addListener(scheduleUpdate);
    }
    if (oldWidget.language != widget.language ||
        oldWidget.controller != widget.controller) {
      scheduleUpdate();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(scheduleUpdate);
    widget.editorFocus.removeListener(scheduleUpdate);
    scroll.dispose();
    super.dispose();
  }

  void scheduleUpdate() {
    if (updateScheduled) return;
    updateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      updateScheduled = false;
      if (!mounted) return;
      final value = widget.controller.value;
      final next = widget.editorFocus.hasFocus
          ? CodeCompletion.forValue(widget.language, value)
          : const <CodeCompletion>[];
      final caret = next.isEmpty ? null : caretInEditor(value.selection.extent);
      if (anchor == null && caret == null) return;
      setState(() {
        editorHeight = stackKey.currentContext?.size?.height ?? 0;
        anchor = caret;
        options = next;
      });
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Rect? caretInEditor(TextPosition position) {
    RenderEditable? editable;
    void findEditable(Element element) {
      if (element is StatefulElement && element.state is EditableTextState) {
        editable = (element.state as EditableTextState).renderEditable;
      } else {
        element.visitChildren(findEditable);
      }
    }

    editorKey.currentContext?.visitChildElements(findEditable);
    final render = editable;
    final stack = stackKey.currentContext?.findRenderObject();
    if (render == null || !render.hasSize || stack is! RenderBox) return null;
    final caret = render.getLocalRectForCaret(position);
    if (caret.bottom < 0 || caret.top > render.size.height) return null;
    return caret.shift(render.localToGlobal(Offset.zero, ancestor: stack));
  }

  void accept(CodeCompletion completion) {
    widget.controller.value = completion.apply(widget.controller.value);
    widget.editorFocus.requestFocus();
  }

  KeyEventResult handleKey(FocusNode node, KeyEvent event) {
    if (!widget.editorFocus.hasFocus ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.tab ||
        HardwareKeyboard.instance.isShiftPressed ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final current = CodeCompletion.forValue(
      widget.language,
      widget.controller.value,
    );
    if (current.isEmpty) return KeyEventResult.ignored;
    accept(current.first);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Focus(
      canRequestFocus: false,
      onKeyEvent: handleKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (editorWidth != constraints.maxWidth) {
            editorWidth = constraints.maxWidth;
            scheduleUpdate();
          }
          final width = constraints.maxWidth.clamp(0.0, 240.0).toDouble();
          final caret = anchor;
          final height = (options.length * 34.0).clamp(0.0, 102.0).toDouble();
          return Stack(
            key: stackKey,
            children: [
              TextField(
                key: editorKey,
                controller: widget.controller,
                focusNode: widget.editorFocus,
                scrollController: scroll,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                maxLines: 9,
                autocorrect: false,
                enableSuggestions: false,
                style: const TextStyle(fontFamily: codeFont),
                decoration: InputDecoration(
                  labelText: widget.label ?? '${widget.language} source',
                  alignLabelWithHint: true,
                ),
              ),
              if (caret != null)
                Positioned(
                  left: caret.left.clamp(0.0, constraints.maxWidth - width),
                  top: caret.bottom + height <= editorHeight
                      ? caret.bottom
                      : (caret.top - height).clamp(0.0, editorHeight),
                  width: width,
                  height: height,
                  child: TextFieldTapRegion(
                    child: Material(
                      elevation: 5,
                      color: Theme.of(context).colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(8),
                      clipBehavior: Clip.antiAlias,
                      child: ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          for (final option in options)
                            InkWell(
                              canRequestFocus: false,
                              onTap: () {
                                final current = CodeCompletion.forValue(
                                  widget.language,
                                  widget.controller.value,
                                );
                                for (final item in current) {
                                  if (item.word == option.word) {
                                    accept(item);
                                    break;
                                  }
                                }
                              },
                              child: SizedBox(
                                height: 34,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                  ),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      option.correction
                                          ? 'Auto-correct: ${option.word}'
                                          : option.word,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: codeFont,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}
