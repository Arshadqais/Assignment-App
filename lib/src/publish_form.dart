part of '../main.dart';

/// Lets teachers write assessment questions, reference answers, and marks from the question paper.
class PublishForm extends StatefulWidget {
  const PublishForm({
    super.key,
    required this.classroom,
    required this.teacherId,
    required this.onSaved,
  });
  final String classroom;
  final String teacherId;
  final Future<void> Function() onSaved;
  @override
  State<PublishForm> createState() => _PublishFormState();
}

class _CriterionDraft {
  final clo = TextEditingController();
  final description = TextEditingController();
  final evidence = TextEditingController();
  final reference = TextEditingController();
  final marks = TextEditingController();

  int? get points => int.tryParse(marks.text);

  Json get payload => {
    'clo': clo.text,
    'description': description.text,
    'evidence': evidence.text,
    'reference': reference.text,
    'points': points,
  };

  void dispose() {
    for (final controller in [clo, description, evidence, reference, marks]) {
      controller.dispose();
    }
  }
}

class _QuestionDraft {
  final prompt = TextEditingController();
  final reference = TextEditingController();
  final criteria = [_CriterionDraft()];
  final referenceFocus = FocusNode();
  Json? promptFile;
  Json? referenceFile;

  int get points => criteria.fold(0, (total, row) => total + (row.points ?? 0));

  Json get payload => {
    'prompt': prompt.text,
    'reference': reference.text,
    'rubric': [for (final row in criteria) row.payload],
  };

  void dispose() {
    prompt.dispose();
    reference.dispose();
    for (final criterion in criteria) {
      criterion.dispose();
    }
    referenceFocus.dispose();
  }
}

/// Manages question and reference fields and submits the assessment to the server.
class _PublishFormState extends State<PublishForm>
    with RequestState<PublishForm> {
  final name = TextEditingController();
  final description = TextEditingController();
  final instructions = TextEditingController();
  final prompt = TextEditingController();
  final reference = TextEditingController();
  final referenceFocus = FocusNode();
  Json? promptFile;
  Json? referenceFile;
  Json? marks;
  Json? checkedPaper;
  final questionDrafts = [_QuestionDraft()];
  bool usePaper = false;
  String get draftKey =>
      'assignment-author-draft:${widget.teacherId}:${widget.classroom}';
  bool hasSavedDraft = false;

  void saveDraft() {
    web.window.localStorage.setItem(
      draftKey,
      jsonEncode({
        'title': name.text,
        'description': description.text,
        'instructions': instructions.text,
        'kind': kind,
        'paper': usePaper,
        'deadline': deadline?.toIso8601String(),
        'prompt': prompt.text,
        'reference': reference.text,
        'promptFile': promptFile,
        'referenceFile': referenceFile,
        'questions': [
          for (final question in questionDrafts)
            {
              ...question.payload,
              'promptFile': question.promptFile,
              'referenceFile': question.referenceFile,
            },
        ],
      }),
    );
    setState(() => hasSavedDraft = true);
  }

  void restoreDraft() {
    final raw = web.window.localStorage.getItem(draftKey);
    if (raw == null) return;
    final draft = jsonDecode(raw) as Json;
    name.text = draft['title'] as String? ?? '';
    description.text = draft['description'] as String? ?? '';
    instructions.text = draft['instructions'] as String? ?? '';
    kind = draft['kind'] as String? ?? 'Written';
    usePaper = draft['paper'] == true;
    deadline = DateTime.tryParse(draft['deadline'] as String? ?? '');
    prompt.text = draft['prompt'] as String? ?? '';
    reference.text = draft['reference'] as String? ?? '';
    promptFile = draft['promptFile'] as Json?;
    referenceFile = draft['referenceFile'] as Json?;
    for (final question in questionDrafts) {
      question.dispose();
    }
    questionDrafts.clear();
    for (final row in rows(draft['questions'])) {
      final question = _QuestionDraft()
        ..prompt.text = row['prompt'] as String
        ..reference.text = row['reference'] as String
        ..promptFile = row['promptFile'] as Json?
        ..referenceFile = row['referenceFile'] as Json?;
      question.criteria.single.dispose();
      question.criteria
        ..clear()
        ..addAll([
          for (final criterion in rows(row['rubric']))
            _CriterionDraft()
              ..clo.text = criterion['clo'] as String
              ..description.text = criterion['description'] as String
              ..evidence.text = criterion['evidence'] as String
              ..reference.text = criterion['reference'] as String
              ..marks.text = criterion['points']?.toString() ?? '',
        ]);
      questionDrafts.add(question);
    }
  }

  Future<void> deleteSavedDraft() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete saved draft?'),
        content: const Text(
          'You can still edit the text currently in the form.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete saved draft'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await run(() async {
        web.window.localStorage.removeItem(draftKey);
        setState(() => hasSavedDraft = false);
      });
    }
  }

  bool get coding => codeLanguages.contains(kind);

  @override
  void initState() {
    super.initState();
    try {
      hasSavedDraft = web.window.localStorage.getItem(draftKey) != null;
      if (hasSavedDraft) restoreDraft();
    } on Object catch (_) {
      hasSavedDraft = false;
    }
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
      if (!mounted ||
          pending ||
          (question != null && !questionDrafts.contains(question)))
        return;
      run(() async {
        final controller = isReference
            ? question?.reference ?? reference
            : question?.prompt ?? prompt;
        final bytes = await readAttachmentBytes(file);
        final response = await api('paper-text', {
          'filename': file.name,
          'file': base64Encode(bytes),
          'save': true,
        });
        if (!mounted) return;
        final text = response['text'] as String;
        final imported = response['attachment'] as Json;
        final selected = await chooseImportedText(
          context,
          controller.text,
          text,
        );
        if (!mounted ||
            selected == null ||
            (question != null && !questionDrafts.contains(question))) {
          await api('remove-attachment', {'id': imported['id']});
          return;
        }
        final previous = question == null
            ? (isReference ? referenceFile : promptFile)
            : (isReference ? question.referenceFile : question.promptFile);
        controller.text = selected;
        setState(() {
          if (question != null) {
            if (isReference) {
              question.referenceFile = imported;
            } else {
              question.promptFile = imported;
            }
          } else if (isReference) {
            referenceFile = imported;
          } else {
            promptFile = imported;
          }
        });
        if (previous != null)
          await api('remove-attachment', {'id': previous['id']});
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

  Widget attachmentButton({
    bool isReference = false,
    _QuestionDraft? question,
  }) => FilledButton.icon(
    style: toolStyle,
    onPressed: pending
        ? null
        : () => pickAttachment(isReference: isReference, question: question),
    icon: const Icon(Icons.attach_file),
    label: Text(
      isReference
          ? 'Attach reference'
          : question == null
          ? 'Attach question paper'
          : 'Attach question file',
    ),
  );

  Widget attachmentName(Json attachment, VoidCallback clear) =>
      attachmentControls(
        attachment,
        onRemove: pending
            ? null
            : () => run(() async {
                await api('remove-attachment', {'id': attachment['id']});
                if (mounted) setState(clear);
              }),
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
    description.dispose();
    instructions.dispose();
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

  int get questionTotal =>
      questionDrafts.fold(0, (sum, question) => sum + question.points);

  Widget marksSummary(int total) => Text(
    total > 20
        ? 'Total assignment marks cannot exceed 20.'
        : 'Total marks: $total / 20 · ${20 - total} remaining',
    style: TextStyle(
      color: total > 20 ? Theme.of(context).colorScheme.error : null,
      fontWeight: FontWeight.bold,
    ),
  );

  Future<void> publish() => run(() async {
    final due = deadline;
    if (due == null) throw Exception('Choose a deadline date and time.');
    if (!usePaper) {
      if (questionTotal > 20)
        throw Exception('Total assignment marks cannot exceed 20.');
      for (final (index, question) in questionDrafts.indexed) {
        if (question.prompt.text.trim().isEmpty) {
          throw Exception('Enter the prompt for Question ${index + 1}.');
        }
        final points = question.points;
        if (points < 1 || points > 20) {
          throw Exception('Enter 1–20 total marks for Question ${index + 1}.');
        }
        for (final row in question.criteria) {
          final marks = row.points;
          if (marks == null ||
              marks < 1 ||
              marks > 20 ||
              row.clo.text.trim().isEmpty ||
              row.description.text.trim().isEmpty ||
              row.evidence.text.trim().isEmpty) {
            throw Exception(
              'Complete each CLO criterion and enter 1–20 marks in Question ${index + 1}.',
            );
          }
        }
      }
    }
    await api('publish', {
      'class_id': widget.classroom,
      'title': name.text,
      'description': description.text,
      'instructions': instructions.text,
      if (usePaper) ...paper,
      'kind': kind,
      'marking': usePaper ? 'paper' : 'blocks',
      if (!usePaper)
        'questions': [for (final question in questionDrafts) question.payload],
      'deadline': due.toUtc().toIso8601String(),
      'attachments': [
        for (final attachment
            in usePaper
                ? [promptFile, referenceFile]
                : [
                    for (final question in questionDrafts) ...[
                      question.promptFile,
                      question.referenceFile,
                    ],
                  ])
          if (attachment != null) attachment['id'],
      ],
    });
    try {
      web.window.localStorage.removeItem(draftKey);
    } on Object catch (_) {
      // The assignment is already published.
    }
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
            if (question.promptFile case final filename?)
              attachmentName(filename, () => question.promptFile = null),
            const SizedBox(height: 12),
            title('CLO rubric · ${question.points} marks'),
            for (final (criterionIndex, criterion) in question.criteria.indexed)
              Padding(
                key: ObjectKey(criterion),
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    field('CLO identifier', criterion.clo),
                    field('Criterion description', criterion.description),
                    field(
                      'Expected evidence (comma-separated)',
                      criterion.evidence,
                    ),
                    field(
                      'Criterion reference (optional)',
                      criterion.reference,
                    ),
                    TextField(
                      controller: criterion.marks,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Maximum marks',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (question.criteria.length > 1)
                      TextButton(
                        onPressed: pending
                            ? null
                            : () {
                                setState(
                                  () => question.criteria.removeAt(
                                    criterionIndex,
                                  ),
                                );
                                WidgetsBinding.instance.addPostFrameCallback(
                                  (_) => criterion.dispose(),
                                );
                              },
                        child: const Text('Remove criterion'),
                      ),
                  ],
                ),
              ),
            TextButton.icon(
              onPressed: pending || question.criteria.length >= 12
                  ? null
                  : () => setState(
                      () => question.criteria.add(_CriterionDraft()),
                    ),
              icon: const Icon(Icons.add),
              label: const Text('Add criterion'),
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
              field(
                'Reference answer (optional)',
                question.reference,
                lines: 4,
              ),
            attachmentButton(isReference: true, question: question),
            if (question.referenceFile case final filename?)
              attachmentName(filename, () => question.referenceFile = null),
            if (questionDrafts.length > 1)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: pending
                      ? null
                      : () {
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
            onPressed: pending || questionDrafts.length >= 10
                ? null
                : () => setState(() => questionDrafts.add(_QuestionDraft())),
            icon: const Icon(Icons.add),
            label: const Text('Add question'),
          ),
          marksSummary(questionTotal),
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
          field('Description (optional)', description, lines: 2),
          field('Instructions (optional)', instructions, lines: 3),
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
            if (promptFile case final filename?)
              attachmentName(filename, () => promptFile = null),
            if (marks case final result?)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    marksSummary(result['total'] as int),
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
            if (referenceFile case final filename?)
              attachmentName(filename, () => referenceFile = null),
          ],
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title(kind == 'Quiz' ? 'Create quiz' : 'Create assignment'),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: pending
                      ? null
                      : () => run(() async => saveDraft()),
                  child: Text(
                    hasSavedDraft ? 'Update saved draft' : 'Save draft',
                  ),
                ),
                if (hasSavedDraft)
                  TextButton(
                    onPressed: pending ? null : deleteSavedDraft,
                    child: const Text('Delete saved draft'),
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use a question paper'),
              value: usePaper,
              onChanged: pending
                  ? null
                  : (value) => setState(() => usePaper = value),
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
                onPressed:
                    pending ||
                        (usePaper
                            ? (marks?['total'] as int? ?? 0) > 20
                            : questionTotal > 20)
                    ? null
                    : publish,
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
