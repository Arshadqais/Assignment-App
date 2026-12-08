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

  void pickAttachment({required bool isReference}) {
    final picker = web.HTMLInputElement()
      ..type = 'file'
      ..accept = '.pdf,.docx,.txt,.md,.py,.cpp,.java,.cs,.dart,.png,.jpg,.jpeg';
    picker.onChange.first.then((_) {
      final file = picker.files?.item(0);
      if (file == null || !mounted || pending) return;
      run(() async {
        if (file.size > 5 * 1024 * 1024) {
          throw Exception('Attachments must be 5 MB or smaller.');
        }
        final controller = isReference ? reference : prompt;
        final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
        final response = await api('paper-text', {
          'filename': file.name,
          'file': base64Encode(bytes),
        });
        if (!mounted) return;
        final text = response['text'] as String;
        final edited = controller.text;
        controller.text = edited.trim().isEmpty ? text : '$edited\n\n$text';
        setState(() {
          if (isReference) {
            referenceFile = file.name;
          } else {
            promptFile = file.name;
          }
        });
      });
    });
    picker.click();
  }

  Widget attachmentButton({bool isReference = false}) => OutlinedButton.icon(
    onPressed: pending ? null : () => pickAttachment(isReference: isReference),
    icon: const Icon(Icons.attach_file),
    label: Text(isReference ? 'Attach reference' : 'Attach question paper'),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title(kind == 'Quiz' ? 'Create quiz' : 'Create assignment'),
        field(kind == 'Quiz' ? 'Quiz title' : 'Assignment title', name),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: kind,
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
        OutlinedButton.icon(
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
        const SizedBox(height: 12),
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
          lines: 8,
          onChanged: (_) => setState(() {}),
        ),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            attachmentButton(),
            OutlinedButton.icon(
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
              label: Text(coding ? 'Check marks and reference' : 'Check marks'),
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
                  Chip(label: Text('Reference matched to Question $number')),
              ],
            ),
          ),
        const SizedBox(height: 14),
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
          field('Teacher reference solution (optional)', reference, lines: 4),
        attachmentButton(isReference: true),
        if (referenceFile case final filename?) attachmentName(filename),
        const SizedBox(height: 12),
        status(),
        Wrap(
          spacing: 10,
          children: [
            FilledButton(
              onPressed: pending
                  ? null
                  : () => run(() async {
                      final due = deadline;
                      if (due == null)
                        throw Exception('Choose a deadline date and time.');
                      await api('publish', {
                        'class_id': widget.classroom,
                        'title': name.text,
                        ...paper,
                        'marking': 'paper',
                        'deadline': due.toUtc().toIso8601String(),
                      });
                      if (mounted) await widget.onSaved();
                    }),
              child: Text(
                kind == 'Quiz' ? 'Publish quiz' : 'Publish assignment',
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
