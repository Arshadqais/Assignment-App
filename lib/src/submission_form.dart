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

class _AnswerDraft {
  final answer = TextEditingController();
  final answerFocus = FocusNode();
  String? diagnostic;
  String? revision;
  bool codePassed = false;
  Uint8List? photo;
  String? attachmentName;

  void dispose() {
    answerFocus.dispose();
    answer.dispose();
  }
}

/// Keeps one submission draft and records student activity.
class _SubmissionFormState extends State<SubmissionForm>
    with RequestState<SubmissionForm> {
  late final List<_AnswerDraft> answers;
  final pasteSamples = <(_AnswerDraft, String)>[];
  bool get questionBlocks => widget.assignment['question_blocks'] == true;
  List<Json> get questions => rows(widget.assignment['questions'] ?? []);
  final reflection = TextEditingController();
  final events = <String>[];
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
    answers = List.generate(
      questionBlocks ? questions.length : 1,
      (_) => _AnswerDraft(),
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
      if (submitting || deadlinePassed(widget.assignment)) return;
      for (final draft in answers) {
        if (!draft.answerFocus.hasFocus) continue;
        final clipboard = (event as web.ClipboardEvent).clipboardData;
        final text = clipboard?.getData('text/plain') ?? '';
        if (text.isNotEmpty) recordPaste(draft, text);
        break;
      }
    }).toJS;
    web.document.addEventListener('paste', pasteListener);
  }

  @override
  void dispose() {
    web.document.removeEventListener('visibilitychange', visibility);
    web.document.removeEventListener('paste', pasteListener);
    for (final draft in answers) {
      draft.dispose();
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

  void recordPaste(_AnswerDraft draft, String text) {
    pasteCount++;
    final normalized = text.replaceAll('\r\n', '\n').trim();
    if (normalized.isNotEmpty) {
      if (pasteSamples.length == 20) pasteSamples.removeAt(0);
      pasteSamples.add((draft, String.fromCharCodes(normalized.runes.take(240))));
    }
    web.window.sessionStorage.setItem(pasteKey, '$pasteCount');
    record('Text pasted into the answer editor');
  }

  Future<void> pasteCode(_AnswerDraft draft) => run(() async {
    final answer = draft.answer;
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
    recordPaste(draft, text);
    draft.answerFocus.requestFocus();
  });

  void pickAnswerAttachment(_AnswerDraft draft) {
    pickTextAttachment((file) {
      if (!mounted || pending || deadlinePassed(widget.assignment)) return;
      run(() async {
        final bytes = await readAttachmentBytes(file);
        final result = await api('answer-text', {
          'assignment': widget.assignment['id'],
          'filename': file.name,
          'file': base64Encode(bytes),
        });
        if (!mounted || deadlinePassed(widget.assignment)) return;
        final imported = result['text'] as String;
        final edited = draft.answer.text;
        final combined = edited.trim().isEmpty ? imported : '$edited\n\n$imported';
        final limit = !questionBlocks && coding && questions.length > 1
            ? questions.length * 12000
            : 12000;
        if (combined.runes.length > limit) {
          throw Exception('The combined answer must be $limit characters or fewer.');
        }
        final filename = file.name.toLowerCase();
        final isImage = filename.endsWith('.png') ||
            filename.endsWith('.jpg') || filename.endsWith('.jpeg');
        draft.photo = isImage ? bytes : null;
        draft.attachmentName = file.name;
        draft.answer.text = combined;
        draft.diagnostic = null;
        record(isImage ? 'OCR transcription added' : 'Answer file imported');
      });
    });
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

  List<Widget> answerFields(_AnswerDraft draft, String language, bool quiz) {
    final answer = draft.answer;
    final answerFocus = draft.answerFocus;
    return [
      if (coding) ...[
        if (!questionBlocks && questions.length > 1)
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
              ? 'Your answer'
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
          FilledButton.icon(
            style: toolStyle,
            onPressed: pending ? null : () => pickAnswerAttachment(draft),
            icon: const Icon(Icons.attach_file),
            label: const Text('Attach answer file'),
          ),
          if (coding)
            FilledButton.icon(
              style: toolStyle,
              onPressed: pending ? null : () => pasteCode(draft),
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
                      draft.codePassed = result['diagnostic'] == null;
                      draft.diagnostic =
                          result['diagnostic'] as String? ??
                          '$language code check passed.';
                      record('$language code checked');
                    }),
              icon: const Icon(Icons.rule),
              label: const Text('Check code'),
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
          FilledButton.icon(
            style: toolStyle,
            icon: const Icon(Icons.history),
            onPressed: pending
                ? null
                : () {
                    if (answer.text.trim().isEmpty ||
                        draft.revision == answer.text)
                      return;
                    draft.revision = answer.text;
                    record('Revision saved');
                  },
            label: const Text('Record revision'),
          ),
        ],
      ),
      if (draft.attachmentName case final filename?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('Imported $filename', style: const TextStyle(color: muted)),
        ),
      if (draft.photo != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              draft.photo!,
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
            style: const TextStyle(fontFamily: codeFont),
          ),
        ),
    ];
  }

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
          if (!questionBlocks)
            Text(
              rows(
                widget.assignment['rubric'],
              ).map((row) => row['clo']).join(' · '),
            ),
          const SizedBox(height: 12),
          if (questionBlocks) ...[
            for (final (index, question) in questions.indexed)
              section('Question ${index + 1} · ${question['points']} marks', [
                SelectableText(question['prompt'] as String),
                if (!closed) ...[
                  const SizedBox(height: 12),
                  ...answerFields(answers[index], language, quiz),
                ],
              ]),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Total marks: ${questions.fold<int>(0, (sum, question) => sum + (question['points'] as int))}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ] else
            section('Instructions', [
              SelectableText(widget.assignment['prompt'] as String),
            ]),
          if (!closed) ...[
            if (!questionBlocks)
              section(coding ? 'Your code' : 'Your answer', [
                ...answerFields(answers.single, language, quiz),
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
                          if (questionBlocks)
                            'answers': [
                              for (final draft in answers)
                                {
                                  'answer': draft.answer.text,
                                  'paste_samples': [
                                    for (final (owner, sample) in pasteSamples)
                                      if (owner == draft) sample,
                                  ],
                                },
                            ]
                          else ...{
                            'answer': answers.single.answer.text,
                            'paste_samples': [
                              for (final (_, sample) in pasteSamples) sample,
                            ],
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
