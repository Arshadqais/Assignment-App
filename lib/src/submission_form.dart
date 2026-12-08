part of '../main.dart';

/// Lets students answer an assessment and optionally transcribe or check their work.
class SubmissionForm extends StatefulWidget {
  const SubmissionForm({
    super.key,
    required this.studentId,
    required this.assignment,
    required this.onSaved,
  });
  final String studentId;
  final Json assignment;
  final Future<void> Function() onSaved;
  @override
  State<SubmissionForm> createState() => _SubmissionFormState();
}

/// Keeps one submission draft and records student activity.
class _SubmissionFormState extends State<SubmissionForm>
    with RequestState<SubmissionForm> {
  final answer = TextEditingController();
  final answerFocus = FocusNode();
  final pasteSamples = <String>[];
  String? diagnostic;
  String? revision;
  bool codePassed = false;
  bool get multiQuestion =>
      rows(widget.assignment['questions'] ?? []).length > 1;
  final reflection = TextEditingController();
  final events = <String>[];
  Uint8List? photo;
  bool submitting = false;
  late bool wasHidden;
  late int tabSwitches;
  late final JSFunction visibility;
  late final JSFunction pasteListener;
  late int pasteCount;

  bool get coding => codeLanguages.contains(widget.assignment['kind']);
  String get pasteKey => '$switchKey:paste';

  String get switchKey =>
      'assignment-switches:${widget.studentId}:${widget.assignment['id']}';

  @override
  void initState() {
    super.initState();
    tabSwitches =
        int.tryParse(web.window.sessionStorage.getItem(switchKey) ?? '') ?? 0;
    wasHidden = web.document.hidden;
    visibility = ((web.Event _) {
      final hidden = web.document.hidden;
      if (hidden && !wasHidden && !submitting) {
        tabSwitches++;
        web.window.sessionStorage.setItem(switchKey, '$tabSwitches');
        record('Assignment tab hidden');
      }
      wasHidden = hidden;
    }).toJS;
    web.document.addEventListener('visibilitychange', visibility);
    pasteCount =
        int.tryParse(web.window.sessionStorage.getItem(pasteKey) ?? '') ?? 0;
    pasteListener = ((web.Event event) {
      if (answerFocus.hasFocus &&
          !submitting &&
          !deadlinePassed(widget.assignment)) {
        final clipboard = (event as web.ClipboardEvent).clipboardData;
        final text = clipboard?.getData('text/plain') ?? '';
        if (text.isNotEmpty) recordPaste(text);
      }
    }).toJS;
    web.document.addEventListener('paste', pasteListener);
  }

  @override
  void dispose() {
    web.document.removeEventListener('visibilitychange', visibility);
    web.document.removeEventListener('paste', pasteListener);
    answerFocus.dispose();
    answer.dispose();
    reflection.dispose();
    super.dispose();
  }

  void record(String action) {
    setState(() {
      if (events.length == 100) events.removeAt(0);
      events.add('${DateTime.now().toUtc().toIso8601String()} · $action');
    });
  }

  void recordPaste(String text) {
    pasteCount++;
    final normalized = text.replaceAll('\r\n', '\n').trim();
    if (normalized.isNotEmpty) {
      if (pasteSamples.length == 20) pasteSamples.removeAt(0);
      pasteSamples.add(String.fromCharCodes(normalized.runes.take(240)));
    }
    web.window.sessionStorage.setItem(pasteKey, '$pasteCount');
    record('Text pasted into the answer editor');
  }

  Future<void> pasteCode() => run(() async {
    final clipboard = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = clipboard?.text;
    if (text == null || text.isEmpty) {
      throw Exception('No text was found on the clipboard.');
    }
    final selection = answer.selection;
    final start = selection.isValid ? selection.start : answer.text.length;
    final end = selection.isValid ? selection.end : start;
    answer.value = TextEditingValue(
      text: answer.text.replaceRange(start, end, text),
      selection: TextSelection.collapsed(offset: start + text.length),
    );
    recordPaste(text);
    answerFocus.requestFocus();
  });

  void pickImage() {
    final picker = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/png,image/jpeg';
    picker.onChange.listen((_) {
      final file = picker.files?.item(0);
      if (file == null || !mounted) return;
      run(() async {
        if (file.size > 5 * 1024 * 1024)
          throw Exception('Images must be 5 MB or smaller.');
        final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
        final result = await api('ocr', {'image': base64Encode(bytes)});
        if (!mounted) return;
        final text = result['text'] as String;
        if (text.trim().isEmpty)
          throw Exception(
            'No text was read. Type the answer or try a clearer image.',
          );
        photo = bytes;
        answer.text = answer.text.trim().isEmpty
            ? text
            : '${answer.text}\n$text';
        record('OCR transcription added');
      });
    });
    picker.click();
  }

  static const navy = Color(0xff092957);
  static final toolStyle = FilledButton.styleFrom(
    backgroundColor: const Color(0xffdbedff),
    foregroundColor: navy,
    disabledBackgroundColor: const Color(0xffedf4fc),
    disabledForegroundColor: const Color(0xff617289),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  );

  Widget section(String heading, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: stroke),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: navy,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Semantics(
                header: true,
                child: Text(
                  heading,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final language = widget.assignment['kind'] as String;
    final quiz = language == 'Quiz';
    final closed = deadlinePassed(widget.assignment);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 6,
            children: [
              Text(
                widget.assignment['title'] as String,
                style: const TextStyle(
                  color: navy,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '$language · ${assessmentDeadlineLabel(context, widget.assignment)}',
                style: const TextStyle(color: muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (closed) const Text('The submission deadline has passed.'),
          Text('Answer pastes recorded: $pasteCount'),
          Text(
            'Tab switches: $tabSwitches · 1 mark deducted per switch',
            style: const TextStyle(color: muted),
          ),
          Text(
            rows(
              widget.assignment['rubric'],
            ).map((row) => row['clo']).join(' · '),
          ),
          const SizedBox(height: 12),
          section('Instructions', [
            SelectableText(widget.assignment['prompt'] as String),
          ]),
          if (!closed) ...[
            section(coding ? 'Your code' : 'Your answer', [
              if (coding) ...[
                if (multiQuestion)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Use one code file. Start each answer with '
                      '${language == 'Python' ? '#' : '//'} Solution 1, then '
                      'use the matching number for each question.',
                    ),
                  ),
                CodeEditor(
                  language: language,
                  controller: answer,
                  editorFocus: answerFocus,
                ),
              ] else
                field(
                  quiz
                      ? 'Quiz answers'
                      : 'Written answer or corrected transcription',
                  answer,
                  lines: 9,
                  focusNode: answerFocus,
                ),
              if (language == 'Java')
                const Text(
                  'Use a Main class with a public static void main method.',
                ),
              Wrap(
                spacing: 8,

                runSpacing: 8,
                children: [
                  if (coding)
                    FilledButton.icon(
                      style: toolStyle,
                      onPressed: pending ? null : pasteCode,
                      icon: const Icon(Icons.content_paste),
                      label: const Text('Paste code'),
                    ),
                  if (coding)
                    FilledButton.icon(
                      style: toolStyle,
                      onPressed: pending
                          ? null
                          : () => run(() async {
                              final result = await api('check', {
                                'answer': answer.text,
                                'kind': language,
                              });
                              if (!mounted) return;
                              codePassed = result['diagnostic'] == null;
                              diagnostic =
                                  result['diagnostic'] as String? ??
                                  '$language code check passed.';
                              record('$language code checked');
                            }),
                      icon: const Icon(Icons.rule),
                      label: const Text('Check code'),
                    )
                  else if (!quiz)
                    FilledButton.icon(
                      style: toolStyle,
                      onPressed: pending ? null : pickImage,
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: const Text('Upload photo for OCR'),
                    ),
                  if (coding)
                    FilledButton.icon(
                      style: toolStyle.copyWith(
                        backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.disabled)
                              ? const Color(0xffedf4fc)
                              : const Color(0xff007f83),
                        ),
                        foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.disabled)
                              ? const Color(0xff617289)
                              : Colors.white,
                        ),
                      ),
                      onPressed: pending
                          ? null
                          : () => run(() async {
                              final result = await api('run', {
                                'answer': answer.text,
                                'kind': language,
                              });
                              if (!mounted) return;
                              codePassed = result['ok'] == true;
                              diagnostic = result['output'] as String;
                              record(
                                result['ok'] == true
                                    ? '$language run completed'
                                    : '$language run failed',
                              );
                            }),
                      icon: const Icon(Icons.play_arrow),
                      label: Text('Run $language'),
                    ),
                  FilledButton.icon(
                    style: toolStyle,
                    icon: const Icon(Icons.history),
                    onPressed: pending
                        ? null
                        : () {
                            if (answer.text.trim().isEmpty ||
                                revision == answer.text)
                              return;
                            revision = answer.text;
                            record('Revision saved');
                          },
                    label: const Text('Record revision'),
                  ),
                ],
              ),
              if (photo != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      photo!,
                      height: 104,
                      semanticLabel: 'Uploaded assignment photo',
                    ),
                  ),
                ),
              if (diagnostic != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: codePassed
                        ? const Color(0xffe3f6ec)
                        : const Color(0xfffbe8e9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    diagnostic!,
                    style: const TextStyle(fontFamily: codeFont),
                  ),
                ),
            ]),
            section('Reflection', [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Briefly explain one decision you made in your answer.',
                ),
              ),
              field(
                'Type your reflection here (required)',
                reflection,
                lines: 3,
              ),
            ]),
            Text(
              '${events.length} assignment activities recorded',
              style: const TextStyle(color: muted),
            ),
            status(),
            const SizedBox(height: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: navy,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: pending
                  ? null
                  : () => run(() async {
                      submitting = true;
                      try {
                        await api('submit', {
                          'assignment': widget.assignment['id'],
                          'answer': answer.text,
                          'paste_samples': pasteSamples,
                          'reflection': reflection.text,
                          'events': events,
                          'tab_switches': tabSwitches,
                          'paste_count': pasteCount,
                        });
                        web.window.sessionStorage.removeItem(switchKey);
                        web.window.sessionStorage.removeItem(pasteKey);
                        if (mounted) await widget.onSaved();
                      } finally {
                        submitting = false;
                      }
                    }),
              child: const Text('Submit and grade'),
            ),
          ],
        ],
      ),
    );
  }
}
