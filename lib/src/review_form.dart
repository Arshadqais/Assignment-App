part of '../main.dart';

class SubmissionReviewTile extends StatelessWidget {
  const SubmissionReviewTile({
    super.key,
    required this.submission,
    required this.onTap,
  });
  final Json submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pastes = submission['paste_count'] as int? ?? 0;
    return Panel(
      flagged: pastes > 0,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          pastes > 0 ? Icons.flag_outlined : Icons.assignment_outlined,
          color: pastes > 0 ? warning : accent,
        ),
        title: Text(submission['title'] as String),
        subtitle: Text(
          "${submission['student']} · ${submission['released'] == null ? 'Needs review' : 'Released'}"
          "${pastes > 0 ? ' · Code pasted ($pastes)' : ''}",
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class ReviewForm extends StatefulWidget {
  const ReviewForm({
    super.key,
    required this.submission,
    required this.assignment,
    required this.onSaved,
  });
  final Json submission;
  final Json assignment;
  final Future<void> Function() onSaved;
  @override
  State<ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<ReviewForm> with RequestState<ReviewForm> {
  late final List<TextEditingController> scores;
  late final TextEditingController feedback;

  @override
  void initState() {
    super.initState();
    final grade =
        (widget.submission['released'] ?? widget.submission['draft']) as Json;
    scores = [
      for (final score in grade['scores'] as List)
        TextEditingController(text: score.toString()),
    ];
    feedback = TextEditingController(text: grade['feedback'] as String);
  }

  @override
  void dispose() {
    for (final controller in [...scores, feedback]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.submission['draft'] as Json;
    final rubric = rows(widget.assignment['rubric']);
    final peer = draft['similarity'] as Json?;
    final tabSwitches = widget.submission['tab_switches'] as int? ?? 0;
    final released = widget.submission['released'] as Json?;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('Review · ${widget.submission['student']}'),
          Text('Draft source · ${draft['source']}'),
          Text(
            'Submitted: ${submissionTimeLabel(context, widget.submission['time'])}',
          ),
          Text(
            'Time taken: ${elapsedLabel(widget.submission['elapsed_seconds'])}',
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.visibility_off_outlined, color: accent),
            title: Text('Recorded tab switches: $tabSwitches'),
            subtitle: Text(
              released?['final_score'] == null
                  ? '1 mark per switch, limited to the earned marks.'
                  : 'Deduction: ${released!['deduction']} · Final marks: ${released['final_score']}',
            ),
          ),
          if (codeLanguages.contains(widget.assignment['kind']))
            Text(
              'Recorded code pastes: ${widget.submission['paste_count'] ?? 0}',
              style: (widget.submission['paste_count'] as int? ?? 0) > 0
                  ? const TextStyle(color: warning, fontWeight: FontWeight.w800)
                  : null,
            ),
          const SizedBox(height: 12),
          title('Plagiarism review'),
          Text(
            peer == null
                ? 'No submissions from other students on this assessment.'
                : '${peer['percent']}% highest similarity · ${peer['compared']} peer submissions checked',
          ),
          if (peer?['student'] != null)
            Text('Closest match: ${peer!['student']}'),
          if (peer != null)
            const Text(
              'Review shared wording or code before drawing a conclusion.',
            ),
          if (peer != null && (peer['phrases'] as List).isNotEmpty)
            Wrap(
              spacing: 6,
              children: [
                for (final phrase in peer['phrases'] as List)
                  Chip(label: Text(phrase as String)),
              ],
            ),
          const SizedBox(height: 14),
          const Text(
            'Submitted answer',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SelectableText(widget.submission['answer'] as String),
          const SizedBox(height: 10),
          const Text(
            'Student reflection',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SelectableText(widget.submission['reflection'] as String),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Teacher reference and activity'),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(widget.assignment['reference'] as String),
              for (final event in widget.submission['events'] as List)
                ListTile(dense: true, title: Text(event as String)),
            ],
          ),
          if (draft['syntax'] != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SelectableText(
                draft['syntax'] as String,
                style: const TextStyle(color: Color(0xffa42e37)),
              ),
            ),
          for (var i = 0; i < rubric.length; i++)
            field(
              '${rubric[i]['clo']} · out of ${rubric[i]['points']}',
              scores[i],
              number: true,
            ),
          field('Feedback visible to the student', feedback, lines: 5),
          status(),
          FilledButton(
            onPressed: pending
                ? null
                : () => run(() async {
                    await api('release', {
                      'id': widget.submission['id'],
                      'feedback': feedback.text,
                      'scores': scores
                          .map((controller) => int.tryParse(controller.text))
                          .toList(),
                    });
                    if (mounted) await widget.onSaved();
                  }),
            child: const Text('Release feedback'),
          ),
        ],
      ),
    );
  }
}
