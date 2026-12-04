part of '../main.dart';

class CriterionFields {
  final clo = TextEditingController();
  final points = TextEditingController(text: '10');
  final evidence = TextEditingController();

  Json get value => {
    'clo': clo.text,
    'points': int.tryParse(points.text),
    'evidence': evidence.text,
  };

  void dispose() {
    clo.dispose();
    points.dispose();
    evidence.dispose();
  }
}

class QuestionFields {
  final prompt = TextEditingController();
  final reference = TextEditingController();
  final criteria = [CriterionFields()];

  Json get value => {
    'prompt': prompt.text,
    'reference': reference.text,
    'rubric': criteria.map((row) => row.value).toList(),
  };

  void dispose() {
    prompt.dispose();
    reference.dispose();
    for (final row in criteria) {
      row.dispose();
    }
  }
}

/// Lets teachers write assessment questions, reference answers, and rubric criteria.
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

/// Manages question and rubric fields and submits the assessment to the server.
class _PublishFormState extends State<PublishForm>
    with RequestState<PublishForm> {
  final name = TextEditingController();
  final questions = [QuestionFields()];
  String kind = 'Written';
  DateTime? deadline;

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
                kind == 'Quiz' ? 'Quiz questions' : 'Question or instructions',
                question.prompt,
                lines: 3,
              ),
              field('Teacher reference solution', question.reference, lines: 4),
              title('CLO rubric'),
              for (final row in question.criteria) ...[
                field('CLO and assessment criterion', row.clo),
                field('Maximum points', row.points, number: true),
                field(
                  'Expected evidence phrases, separated by commas',
                  row.evidence,
                ),
              ],
              OutlinedButton.icon(
                onPressed: pending || question.criteria.length >= 12
                    ? null
                    : () => setState(
                        () => question.criteria.add(CriterionFields()),
                      ),
                icon: const Icon(Icons.add),
                label: const Text('Add criterion'),
              ),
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
