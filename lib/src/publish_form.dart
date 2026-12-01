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

class _PublishFormState extends State<PublishForm>
    with RequestState<PublishForm> {
  final name = TextEditingController();
  final prompt = TextEditingController();
  final reference = TextEditingController();
  final criteria = [CriterionFields()];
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
    for (final input in [name, prompt, reference]) {
      input.dispose();
    }
    for (final row in criteria) {
      row.dispose();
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
        field(
          kind == 'Quiz' ? 'Quiz questions' : 'Question or instructions',
          prompt,
          lines: 3,
        ),
        field('Teacher reference solution', reference, lines: 4),
        title('CLO rubric'),
        for (final row in criteria) ...[
          field('CLO and assessment criterion', row.clo),
          field('Maximum points', row.points, number: true),
          field('Expected evidence phrases, separated by commas', row.evidence),
        ],
        status(),
        Wrap(
          spacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: pending || criteria.length >= 12
                  ? null
                  : () => setState(() => criteria.add(CriterionFields())),
              icon: const Icon(Icons.add),
              label: const Text('Add criterion'),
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
                        'prompt': prompt.text,
                        'reference': reference.text,
                        'kind': kind,
                        'deadline': due.toUtc().toIso8601String(),
                        'rubric': criteria.map((r) => r.value).toList(),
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
