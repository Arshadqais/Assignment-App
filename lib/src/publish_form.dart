part of '../main.dart';

class QuestionFields {
  final prompt = TextEditingController();
  final reference = TextEditingController();
  String? promptFile;
  String? referenceFile;
  Json? marks;

  Json get value => {
    'prompt': prompt.text,
    'reference': reference.text,
    'marking': 'paper',
  };

  void dispose() {
    prompt.dispose();
    reference.dispose();
  }
}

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
  final questions = [QuestionFields()];
  String kind = 'Written';
  DateTime? deadline;

  void pickAttachment(QuestionFields question, {required bool reference}) {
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
        final controller = reference ? question.reference : question.prompt;
        final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
        final response = await api('paper-text', {
          'filename': file.name,
          'file': base64Encode(bytes),
        });
        if (!mounted) return;
        final text = response['text'] as String;
        setState(() {
          final edited = controller.text;
          controller.text = edited.trim().isEmpty ? text : '$edited\n\n$text';
          if (reference) {
            question.referenceFile = file.name;
          } else {
            question.promptFile = file.name;
            question.marks = null;
          }
        });
      });
    });
    picker.click();
  }

  Widget attachmentButton(QuestionFields question, {bool reference = false}) =>
      OutlinedButton.icon(
        onPressed: pending
            ? null
            : () => pickAttachment(question, reference: reference),
        icon: const Icon(Icons.attach_file),
        label: Text(reference ? 'Attach reference' : 'Attach question paper'),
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
    for (final question in questions) {
      question.dispose();
    }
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
            onChanged: (value) => setState(() => kind = value!),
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
        for (final (index, question)
            in (codeLanguages.contains(kind) ? questions : questions.take(1))
                .indexed)
          Column(
            key: ObjectKey(question),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (codeLanguages.contains(kind)) ...[
                title('Question ${index + 1}'),
                if (index > 0)
                  TextButton(
                    onPressed: pending
                        ? null
                        : () {
                            setState(() => questions.remove(question));
                            WidgetsBinding.instance.addPostFrameCallback(
                              (_) => question.dispose(),
                            );
                          },
                    child: Text('Remove question ${index + 1}'),
                  ),
              ],
              field(
                kind == 'Quiz' ? 'Quiz questions' : 'Question paper',
                question.prompt,
                lines: 8,
                onChanged: (_) {
                  setState(() => question.marks = null);
                },
              ),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  attachmentButton(question),
                  OutlinedButton.icon(
                    onPressed: pending || question.prompt.text.trim().isEmpty
                        ? null
                        : () => run(() async {
                            final prompt = question.prompt.text;
                            final marks = await api('paper-marks', {
                              'prompt': prompt,
                            });
                            if (mounted && question.prompt.text == prompt) {
                              setState(() => question.marks = marks);
                            }
                          }),
                    icon: const Icon(Icons.fact_check_outlined),
                    label: const Text('Check marks'),
                  ),
                ],
              ),
              if (question.promptFile case final filename?)
                attachmentName(filename),
              if (question.marks case final marks?)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Chip(label: Text("Total: ${marks['total']} marks")),
                      for (final part in rows(marks['parts']))
                        Chip(
                          label: Text("${part['label']} · ${part['points']}"),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              field(
                'Teacher reference solution (optional)',
                question.reference,
                lines: 4,
              ),
              attachmentButton(question, reference: true),
              if (question.referenceFile case final filename?)
                attachmentName(filename),
              const SizedBox(height: 12),
            ],
          ),
        const SizedBox(height: 12),
        status(),
        Wrap(
          spacing: 10,
          children: [
            if (codeLanguages.contains(kind))
              OutlinedButton.icon(
                onPressed: pending || questions.length >= 6
                    ? null
                    : () => setState(() => questions.add(QuestionFields())),
                icon: const Icon(Icons.add),
                label: const Text('Add question'),
              ),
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
                        if (codeLanguages.contains(kind) &&
                            questions.length > 1)
                          'questions': questions
                              .map((question) => question.value)
                              .toList()
                        else
                          ...questions.first.value,
                        'kind': kind,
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
