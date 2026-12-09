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
  bool codePassed = false;
  Json? attachment;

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
  Json? runner;
  late final JSFunction pasteListener;
  late int pasteCount;

  bool get coding => codeLanguages.contains(widget.assignment['kind']);
  String get pasteKey => '$assessmentKey:paste';
  String get draftKey => '$assessmentKey:draft';

  void restoreDraft() {
    try {
      final raw = web.window.localStorage.getItem(draftKey);
      if (raw == null) return;
      final draft = jsonDecode(raw);
      if (draft is! Json || draft['answers'] is! List) return;
      final stored = draft['answers'] as List;
      if (stored.length != answers.length ||
          stored.any((text) => text is! String))
        return;
      for (final (index, answer) in answers.indexed) {
        answer.answer.text = stored[index] as String;
      }
      reflection.text = draft['reflection'] as String? ?? '';
      final savedPastes = draft['pasteSamples'];
      if (savedPastes is List) {
        for (final item in savedPastes.whereType<List>()) {
          if (item.length == 2 && item[0] is int && item[1] is String &&
              (item[0] as int) >= 0 && (item[0] as int) < answers.length) {
            pasteSamples.add((answers[item[0] as int], item[1] as String));
          }
        }
      }
      final files = draft['attachments'];
      if (files is List && files.length == answers.length) {
        for (final (index, answer) in answers.indexed) {
          if (files[index] case final Json attachment)
            answer.attachment = attachment;
        }
      }
    } on Object catch (_) {
      // Storage may be disabled by browser policy.
    }
  }

  void persistDraft() {
    try {
      web.window.localStorage.setItem(
        draftKey,
        jsonEncode({
          'answers': [for (final draft in answers) draft.answer.text],
          'attachments': [for (final draft in answers) draft.attachment],
          'reflection': reflection.text,
          'pasteSamples': [for (final (owner, text) in pasteSamples) [answers.indexOf(owner), text]],
        }),
      );
    } on Object catch (_) {
      // The current editor still works when persistent browser storage is unavailable.
    }
  }

  void clearDraft() {
    try {
      web.window.localStorage.removeItem(draftKey);
    } on Object catch (_) {
      // Submission has already succeeded.
    }
  }

  String get assessmentKey =>
      'assignment-switches:${widget.studentId}:${widget.assignment['id']}';

  Future<void> loadRunner() async {
    try {
      final dependencies = await api('dependencies');
      final status =
          (dependencies['runners'] as Json?)?[widget.assignment['kind']]
              as Json?;
      if (mounted) setState(() => runner = status);
    } on Exception {
      // The action endpoint can give a specific diagnostic if status was unavailable.
    }
  }

  @override
  void initState() {
    super.initState();
    if (coding) loadRunner();
    answers = List.generate(
      questionBlocks ? questions.length : 1,
      (_) => _AnswerDraft(),
    );
    restoreDraft();
    for (final draft in answers) {
      draft.answer.addListener(persistDraft);
    }
    reflection.addListener(persistDraft);
    pasteCount =
        int.tryParse(web.window.sessionStorage.getItem(pasteKey) ?? '') ?? 0;
    if (pasteCount < pasteSamples.length) pasteCount = pasteSamples.length;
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
      pasteSamples.add((
        draft,
        String.fromCharCodes(normalized.runes.take(240)),
      ));
    }
    web.window.sessionStorage.setItem(pasteKey, '$pasteCount');
    persistDraft();
    record('Text pasted into the answer editor');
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
    final unavailable = runner?['available'] == false;
    return [
      if (coding && unavailable)
        Text(
          "Start Docker, then run ${runner!['setup']} and reopen this assignment.",
        ),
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
          quiz ? 'Your answer' : 'Written answer',
          answer,
          lines: 9,
          focusNode: answerFocus,
        ),
      if (language == 'Java')
        const Text('Use a Main class with a public static void main method.'),
      if (coding)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              style: toolStyle,
              onPressed: pending || (unavailable && language != "Python")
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
              onPressed: pending || unavailable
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
          ],
        ),
      if (draft.attachment case final attachment?)
        attachmentControls(
          attachment,
          onRemove: pending
              ? null
              : () => run(() async {
                  await api('remove-attachment', {'id': attachment['id']});
                  if (!mounted) return;
                  setState(() {
                    draft.attachment = null;
                  });
                  persistDraft();
                }),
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
          if (coding)
            Text(
              pasteCount == 0
                  ? 'Pasting code into the answer editor may result in zero marks for that question.'
                  : 'Code paste recorded. Pasted code that remains in the answer may receive zero marks after review.',
              style: TextStyle(color: pasteCount > 0 ? Theme.of(context).colorScheme.error : muted),
            ),
          for (final key in ['description', 'instructions'])
            if ((widget.assignment[key] as String? ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SelectableText(widget.assignment[key] as String),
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
            if (!coding)
              section('Reflection', [
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Briefly explain one decision you made in your answer.',
                  ),
                ),
                field('Reflection (optional)', reflection, lines: 3),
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
                        final result = await api('submit', {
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
                          'attachments': [
                            for (final draft in answers)
                              if (draft.attachment case final attachment?)
                                attachment['id'],
                          ],
                          'events': events,
                          'paste_count': pasteCount,
                        });
                        web.window.sessionStorage.removeItem(pasteKey);
                        clearDraft();
                        if (mounted) {
                          await showDialog<void>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              title: const Text('Assignment submitted'),
                              content: SelectableText(
                                "Receipt: ${result['receipt']}",
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog),
                                  child: const Text('Done'),
                                ),
                              ],
                            ),
                          );
                        }
                        if (mounted) await widget.onSaved();
                      } finally {
                        submitting = false;
                      }
                    }),
              child: const Text('Submit assignment'),
            ),
          ],
        ],
      ),
    );
  }
}
