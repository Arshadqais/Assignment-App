part of '../main.dart';

/// Lets teachers write assessment questions, reference answers, and marks from the question paper.
class PublishForm extends StatefulWidget {
  const PublishForm({
    super.key,
    required this.classroom,
    required this.onSaved,
  });
  final String classroom;
  final Future<void> Function() onSaved;
  @override
  State<PublishForm> createState() => _PublishFormState();
}

class _QuestionDraft {
  final prompt = TextEditingController();
  final reference = TextEditingController();
  final marks = TextEditingController();
  final referenceFocus = FocusNode();
  String? promptFile;
  String? referenceFile;

  int? get points => int.tryParse(marks.text.trim());

  Json get payload => {
    'prompt': prompt.text,
    'reference': reference.text,
    'points': points,
  };

  void dispose() {
    prompt.dispose();
    reference.dispose();
    marks.dispose();
    referenceFocus.dispose();
  }
}

/// Manages question and reference fields and submits the assessment to the server.
class _PublishFormState extends State<PublishForm>
    with RequestState<PublishForm> {
  final name = TextEditingController();
  final prompt = TextEditingController();
  final reference = TextEditingController();
  final referenceFocus = FocusNode();
  String? promptFile;
  String? referenceFile;
  Json? marks;
  Json? checkedPaper;
  final questionDrafts = [_QuestionDraft()];
  bool usePaper = false;

  bool get coding => codeLanguages.contains(kind);

  @override
  void initState() {
    super.initState();
    reference.addListener(clearMarks);
    prompt.addListener(clearMarks);
  }

  void clearMarks() {
    if (marks != null &&
        (checkedPaper?['prompt'] != prompt.text ||
            checkedPaper?['reference'] != reference.text)) {
      setState(() => marks = null);
    }
  }

  Json get paper => {
    'prompt': prompt.text,
    'reference': reference.text,
    'kind': kind,
  };
  String kind = 'Written';
  DateTime? deadline;

  void pickAttachment({required bool isReference, _QuestionDraft? question}) {
    pickTextAttachment((file) {
      if (!mounted || pending ||
          (question != null && !questionDrafts.contains(question))) return;
      run(() async {
        final controller = isReference
            ? question?.reference ?? reference
            : question?.prompt ?? prompt;
        final bytes = await readAttachmentBytes(file);
        final response = await api('paper-text', {
          'filename': file.name,
          'file': base64Encode(bytes),
        });
        if (!mounted) return;
        final text = response['text'] as String;
        final edited = controller.text;
        controller.text = edited.trim().isEmpty ? text : '$edited\n\n$text';
        setState(() {
          if (question != null) {
            if (isReference) {
              question.referenceFile = file.name;
            } else {
              question.promptFile = file.name;
            }
          } else if (isReference) {
            referenceFile = file.name;
          } else {
            promptFile = file.name;
          }
        });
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
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  );

  Widget attachmentButton({bool isReference = false, _QuestionDraft? question}) => FilledButton.icon(
    style: toolStyle,
    onPressed: pending
        ? null
        : () => pickAttachment(isReference: isReference, question: question),
    icon: const Icon(Icons.attach_file),
    label: Text(isReference
        ? 'Attach reference'
        : question == null ? 'Attach question paper' : 'Attach question file'),
  );

  Widget attachmentName(String filename) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text('Imported $filename', style: const TextStyle(color: muted)),
  );

  Future<void> chooseDeadline() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: deadline ?? now,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateTime(now.year + 10),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        deadline ?? now.add(const Duration(hours: 1)),
      ),
    );
    if (time == null || !mounted) return;
    setState(() {
      deadline = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    });
  }

  @override
  void dispose() {
    name.dispose();
    prompt.dispose();
    reference.dispose();
    referenceFocus.dispose();
    for (final question in questionDrafts) {
      question.dispose();
    }
    super.dispose();
  }

  Widget section(String heading, IconData icon, List<Widget> children) =>
      Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: stroke),
          borderRadius: BorderRadius.circular(14),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: navy,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        heading,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ],
        ),
      );

  Future<void> publish() => run(() async {
    final due = deadline;
    if (due == null) throw Exception('Choose a deadline date and time.');
    if (!usePaper) {
      for (final (index, question) in questionDrafts.indexed) {
        if (question.prompt.text.trim().isEmpty) {
          throw Exception('Enter the prompt for Question ${index + 1}.');
        }
        final points = question.points;
        if (points == null || points < 1 || points > 1000) {
          throw Exception('Enter 1–1000 marks for Question ${index + 1}.');
        }
      }
    }
    await api('publish', {
      'class_id': widget.classroom,
      'title': name.text,
      if (usePaper) ...paper,
      'kind': kind,
      'marking': usePaper ? 'paper' : 'blocks',
      if (!usePaper) 'questions': [
        for (final question in questionDrafts) question.payload,
      ],
      'deadline': due.toUtc().toIso8601String(),
    });
    if (mounted) await widget.onSaved();
  });

  Widget questionBlocks() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, question) in questionDrafts.indexed)
        Padding(
          key: ObjectKey(question),
          padding: const EdgeInsets.only(bottom: 12),
          child: section('Question ${index + 1}', Icons.description_outlined, [
            field('Question prompt', question.prompt, lines: 4),
            attachmentButton(question: question),
            if (question.promptFile case final filename?) attachmentName(filename),
            const SizedBox(height: 12),
            TextField(
              controller: question.marks,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Marks',
                helperText: '1–1000',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            if (coding)
              CodeEditor(
                language: kind,
                controller: question.reference,
                editorFocus: question.referenceFocus,
                label: 'Reference solution (optional)',
              )
            else
              field('Reference answer (optional)', question.reference, lines: 4),
            attachmentButton(isReference: true, question: question),
            if (question.referenceFile case final filename?) attachmentName(filename),
            if (questionDrafts.length > 1)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: pending ? null : () {
                    setState(() => questionDrafts.removeAt(index));
                    WidgetsBinding.instance.addPostFrameCallback(
                      (_) => question.dispose(),
                    );
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text('Remove question ${index + 1}'),
                ),
              ),
          ]),
        ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            style: toolStyle,
            onPressed: pending || questionDrafts.length >= 6
                ? null
                : () => setState(() => questionDrafts.add(_QuestionDraft())),
            icon: const Icon(Icons.add),
            label: const Text('Add question'),
          ),
          Text(
            'Total marks: ${questionDrafts.fold<int>(0, (sum, question) => sum + (question.points ?? 0))}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Panel(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 780;
        final details = section('Assignment details', Icons.tune_outlined, [
          field(kind == 'Quiz' ? 'Quiz title' : 'Assignment title', name),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: DropdownButtonFormField<String>(
              initialValue: kind,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Assignment type'),
              items: [
                const DropdownMenuItem(
                  value: 'Written',
                  child: Text('Written or handwritten'),
                ),
                const DropdownMenuItem(
                  value: 'Quiz',
                  child: Text('Quiz (short answer)'),
                ),
                for (final language in codeLanguages)
                  DropdownMenuItem(value: language, child: Text(language)),
              ],
              onChanged: pending
                  ? null
                  : (value) => setState(() {
                      kind = value!;
                      marks = null;
                    }),
            ),
          ),
          FilledButton.icon(
            style: toolStyle,
            onPressed: pending ? null : chooseDeadline,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              deadline == null
                  ? 'Choose deadline date and time'
                  : assessmentDeadlineLabel(context, {
                      'deadline': deadline!.toIso8601String(),
                    }),
            ),
          ),
        ]);
        final questions = section(
          'Question paper',
          Icons.description_outlined,
          [
            if (coding)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Text(
                  'For multiple questions, number them in this paper and '
                  'include the marks on each question heading.',
                ),
              ),
            field(
              kind == 'Quiz' ? 'Quiz questions' : 'Question paper',
              prompt,
              lines: wide ? 15 : 8,
              onChanged: (_) => setState(() {}),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                attachmentButton(),
                FilledButton.icon(
                  style: toolStyle,
                  onPressed: pending || prompt.text.trim().isEmpty
                      ? null
                      : () => run(() async {
                          final snapshot = paper;
                          final result = await api('paper-marks', snapshot);
                          if (mounted &&
                              snapshot.entries.every(
                                (entry) => paper[entry.key] == entry.value,
                              )) {
                            setState(() {
                              checkedPaper = snapshot;
                              marks = result;
                            });
                          }
                        }),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(
                    coding ? 'Check marks and reference' : 'Check marks',
                  ),
                ),
              ],
            ),
            if (promptFile case final filename?) attachmentName(filename),
            if (marks case final result?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(label: Text("Total: ${result['total']} marks")),
                    for (final part in rows(result['parts']))
                      Chip(label: Text("${part['label']} · ${part['points']}")),
                    for (final number in result['reference_matches'] as List)
                      Chip(
                        label: Text('Reference matched to Question $number'),
                      ),
                  ],
                ),
              ),
          ],
        );
        final solution = section(
          'Teacher reference solution',
          Icons.menu_book_outlined,
          [
            if (coding) ...[
              CodeEditor(
                language: kind,
                controller: reference,
                editorFocus: referenceFocus,
                label: 'Teacher reference solution (optional)',
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'For a numbered paper, start each reference with '
                  '${kind == 'Python' ? '#' : '//'} Solution 1, then use the matching number for each question.',
                ),
              ),
            ] else
              field(
                'Teacher reference solution (optional)',
                reference,
                lines: 4,
              ),
            attachmentButton(isReference: true),
            if (referenceFile case final filename?) attachmentName(filename),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title(kind == 'Quiz' ? 'Create quiz' : 'Create assignment'),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use a question paper'),
              value: usePaper,
              onChanged: pending ? null : (value) => setState(() => usePaper = value),
            ),
            if (!usePaper) ...[
              details,
              const SizedBox(height: 12),
              questionBlocks(),
            ] else if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: questions),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [details, const SizedBox(height: 16), solution],
                    ),
                  ),
                ],
              )
            else ...[
              details,
              const SizedBox(height: 12),
              questions,
              const SizedBox(height: 12),
              solution,
            ],
            const SizedBox(height: 14),
            status(),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                ),
                onPressed: pending ? null : publish,
                child: Text(
                  kind == 'Quiz' ? 'Publish quiz' : 'Publish assignment',
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}
