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

class QuestionDraft {
  final answer = TextEditingController();
  final focus = FocusNode();
  final pasteSamples = <String>[];
  String? diagnostic;
  String? revision;
  bool codePassed = false;

  void dispose() {
    focus.dispose();
    answer.dispose();
  }
}

/// Keeps per-question drafts, records activity, and sends the completed submission.
class _SubmissionFormState extends State<SubmissionForm>
    with RequestState<SubmissionForm> {
  late final List<Json> questions;
  late final List<QuestionDraft> drafts;
  int active = 0;

  QuestionDraft get draft => drafts[active];
  TextEditingController get answer => draft.answer;
  FocusNode get answerFocus => draft.focus;
  bool get multiQuestion => questions.length > 1;
  final reflection = TextEditingController();
  final events = <String>[];
  Uint8List? photo;
  bool instructions = false;
  bool submitting = false;
  late bool wasHidden;
  late int tabSwitches;
  late final JSFunction visibility;
  late final JSFunction pasteListener;
  late int pasteCount;
  final sampledDrafts = <QuestionDraft>[];

  bool get coding => codeLanguages.contains(widget.assignment['kind']);
  String get pasteKey => '$switchKey:paste';

  String get switchKey =>
      'assignment-switches:${widget.studentId}:${widget.assignment['id']}';

  @override
  void initState() {
    super.initState();
    questions = rows(widget.assignment['questions'] ?? []);
    drafts = List.generate(
      questions.isEmpty ? 1 : questions.length,
      (_) => QuestionDraft(),
    );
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
    for (final item in drafts) {
      item.dispose();
    }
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
      if (sampledDrafts.length == 20) {
        sampledDrafts.removeAt(0).pasteSamples.removeAt(0);
      }
      sampledDrafts.add(draft);
      draft.pasteSamples.add(String.fromCharCodes(normalized.runes.take(240)));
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

  @override
  Widget build(BuildContext context) {
    final language = widget.assignment['kind'] as String;
    final quiz = language == 'Quiz';
    final closed = deadlinePassed(widget.assignment);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(widget.assignment['title'] as String),
          Text(
            '$language · ${assessmentDeadlineLabel(context, widget.assignment)}',
          ),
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
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(coding ? 'Submit code' : 'Your answer'),
              ),
              const ButtonSegment(value: true, label: Text('Instructions')),
            ],
            selected: {instructions},
            onSelectionChanged: (values) =>
                setState(() => instructions = values.single),
          ),
          const SizedBox(height: 14),
          if (multiQuestion) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final (index, _) in questions.indexed)
                  ChoiceChip(
                    label: Text('Question ${index + 1}'),
                    selected: active == index,
                    onSelected: pending
                        ? null
                        : (_) {
                            answerFocus.unfocus();
                            setState(() => active = index);
                          },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SelectableText(questions[active]['prompt'] as String),
            const SizedBox(height: 12),
          ] else if (instructions || quiz || closed)
            SelectableText(widget.assignment['prompt'] as String),
          if (!instructions && !closed) ...[
            if (coding)
              CodeEditor(
                key: ValueKey(active),
                language: language,
                controller: answer,
                editorFocus: answerFocus,
              )
            else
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
              children: [
                if (coding)
                  OutlinedButton.icon(
                    onPressed: pending ? null : pasteCode,
                    icon: const Icon(Icons.content_paste),
                    label: const Text('Paste code'),
                  ),
                if (coding)
                  OutlinedButton.icon(
                    onPressed: pending
                        ? null
                        : () => run(() async {
                            final result = await api('check', {
                              'answer': answer.text,
                              'kind': language,
                            });
                            if (!mounted) return;
                            draft.codePassed = result['diagnostic'] == null;
                            draft.diagnostic =
                                result['diagnostic'] as String? ??
                                '$language code check passed.';
                            record('$language code checked');
                          }),
                    icon: const Icon(Icons.rule),
                    label: const Text('Check code'),
                  )
                else if (!quiz)
                  OutlinedButton.icon(
                    onPressed: pending ? null : pickImage,
                    icon: const Icon(Icons.document_scanner_outlined),
                    label: const Text('Upload photo for OCR'),
                  ),
                if (coding)
                  OutlinedButton.icon(
                    onPressed: pending
                        ? null
                        : () => run(() async {
                            final result = await api('run', {
                              'answer': answer.text,
                              'kind': language,
                            });
                            if (!mounted) return;
                            draft.codePassed = result['ok'] == true;
                            draft.diagnostic = result['output'] as String;
                            record(
                              result['ok'] == true
                                  ? '$language run completed'
                                  : '$language run failed',
                            );
                          }),
                    icon: const Icon(Icons.play_arrow),
                    label: Text('Run $language'),
                  ),
                OutlinedButton(
                  onPressed: pending
                      ? null
                      : () {
                          if (answer.text.trim().isEmpty ||
                              draft.revision == answer.text)
                            return;
                          draft.revision = answer.text;
                          record('Revision saved');
                        },
                  child: const Text('Record revision'),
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
            if (draft.diagnostic != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: draft.codePassed
                      ? const Color(0xffe3f6ec)
                      : const Color(0xfffbe8e9),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SelectableText(
                  draft.diagnostic!,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '${events.length} assignment activities recorded',
                style: const TextStyle(color: muted),
              ),
            ),
            field(
              'Reflection (required) · Explain one decision',
              reflection,
              lines: 3,
            ),
            status(),
            FilledButton(
              onPressed: pending
                  ? null
                  : () => run(() async {
                      final blank = drafts.indexWhere(
                        (item) => item.answer.text.trim().isEmpty,
                      );
                      if (multiQuestion && blank != -1) {
                        setState(() => active = blank);
                        throw Exception(
                          'Enter an answer for question ${blank + 1}.',
                        );
                      }
                      submitting = true;
                      try {
                        await api('submit', {
                          'assignment': widget.assignment['id'],
                          if (multiQuestion)
                            'answers': [
                              for (final item in drafts)
                                {
                                  'answer': item.answer.text,
                                  'paste_samples': item.pasteSamples,
                                },
                            ]
                          else ...{
                            'answer': answer.text,
                            'paste_samples': draft.pasteSamples,
                          },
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
