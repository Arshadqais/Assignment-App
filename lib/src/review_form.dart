part of '../main.dart';

/// Summarizes a submission and opens its report when selected.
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
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.assignment_outlined, color: accent),
        title: Text(submission['title'] as String),
        subtitle: Text(
          "${submission['student']} · ${submission['released'] == null ? (submission['grading_status'] ?? 'Awaiting review') : 'Released'}"
          "${pastes > 0 ? ' · Recorded pastes ($pastes)' : ''}",
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

/// Shows the teacher a submitted answer, its grading results, and peer comparisons.
class SubmissionReport extends StatefulWidget {
  const SubmissionReport({
    super.key,
    required this.submission,
    required this.assignment,
    required this.onReleased,
  });

  final Json submission;
  final Json assignment;
  final Future<void> Function() onReleased;

  @override
  State<SubmissionReport> createState() => _SubmissionReportState();
}

class _SubmissionReportState extends State<SubmissionReport>
    with RequestState<SubmissionReport> {
  Json get submission => widget.submission;
  Json get assignment => widget.assignment;

  Future<void> reviewGrade() async {
    final grade = (submission['released'] ?? submission['draft']) as Json;
    final scores = List<int>.from(grade['scores'] as List);
    final rubric = rows(assignment['rubric']);
    final controllers = [
      for (final score in scores) TextEditingController(text: '$score'),
    ];
    final feedback = TextEditingController(
      text: submission['released'] == null
          ? ''
          : grade['feedback'] as String? ?? '',
    );
    final form = GlobalKey<FormState>();
    try {
      final approved = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Approve and release grade'),
          content: SizedBox(
            width: 460,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final (index, criterion) in rubric.indexed)
                      TextFormField(
                        controller: controllers[index],
                        decoration: InputDecoration(
                          labelText:
                              "${criterion['clo']} (0–${criterion['points']})",
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          final score = int.tryParse(value ?? '');
                          final maximum = criterion['points'] as int;
                          return score == null || score < 0 || score > maximum
                              ? 'Enter a score from 0 to $maximum.'
                              : null;
                        },
                      ),
                    TextFormField(
                      controller: feedback,
                      decoration: const InputDecoration(
                        labelText: 'Teacher feedback',
                      ),
                      maxLines: 4,
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'Enter feedback for the student.'
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(dialog, true);
              },
              child: const Text('Release'),
            ),
          ],
        ),
      );
      if (approved != true || !mounted) return;
      await run(() async {
        await api('release-grade', {
          'submission': submission['id'],
          'scores': [
            for (final controller in controllers) int.parse(controller.text),
          ],
          'feedback': feedback.text,
        });
        if (mounted) await widget.onReleased();
      });
    } finally {
      for (final controller in [...controllers, feedback]) {
        controller.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = submission['draft'] as Json;

    final peer = draft['similarity'] as Json?;
    final tabSwitches = submission['tab_switches'] as int? ?? 0;
    final released = submission['released'] as Json?;
    final findings = rows(draft['findings'] ?? []);
    final matchPercent = released?['match_percent'];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('Submission report · ${submission['student']}'),
          Text('Automatic grading method: ${draft['source']}'),
          for (final (index, criterion) in rows(assignment['rubric']).indexed)
            if (index < (draft['scores'] as List).length)
              Text(
                "Automatic estimate · ${criterion['clo']}: ${draft['scores'][index]} / ${criterion['points']}",
              ),
          status(),
          FilledButton(
            onPressed: pending ? null : reviewGrade,
            child: Text(
              released == null ? 'Review and release' : 'Revise released grade',
            ),
          ),
          TextButton(
            onPressed: pending
                ? null
                : () => run(() async {
                    await api('regrade', {'submission': submission['id']});
                    if (mounted) await widget.onReleased();
                  }),
            child: const Text('Regrade automatically'),
          ),
          if (rows(submission['grading_revisions'] ?? []).isNotEmpty ||
              rows(submission['automatic_revisions'] ?? []).isNotEmpty)
            ExpansionTile(
              title: const Text('Previous grading revisions'),
              children: [
                for (final grade in rows(
                  submission['grading_revisions'] ?? [],
                ).reversed)
                  ListTile(
                    title: Text("Released score: ${grade['final_score']}"),
                    subtitle: Text(grade['feedback'] as String? ?? ''),
                  ),
                for (final grade in rows(
                  submission['automatic_revisions'] ?? [],
                ).reversed)
                  ListTile(
                    title: Text("Automatic scores: ${grade['scores']}"),
                    subtitle: Text(grade['feedback'] as String? ?? ''),
                  ),
              ],
            ),
          TextButton(
            onPressed: pending || submission['resubmission_allowed'] == true
                ? null
                : () => run(() async {
                    await api('allow-resubmission', {
                      'submission': submission['id'],
                    });
                    if (mounted) await widget.onReleased();
                  }),
            child: Text(
              submission['resubmission_allowed'] == true
                  ? 'Resubmission allowed'
                  : 'Allow one resubmission',
            ),
          ),
          if (rows(submission['submission_revisions'] ?? []).isNotEmpty)
            ExpansionTile(
              title: const Text('Previous submissions'),
              children: [
                for (final previous in rows(
                  submission['submission_revisions'],
                ).reversed)
                  ListTile(
                    title: Text(submissionTimeLabel(context, previous['time'])),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(previous['answer'] as String),
                        for (final attachment in rows(
                          previous['attachments'] ?? [],
                        ))
                          attachmentControls(attachment),
                      ],
                    ),
                  ),
              ],
            ),
          if (matchPercent != null)
            Text('Rubric score: $matchPercent%'),
          if (released == null)
            Text(submission['grading_status'] as String? ?? 'Awaiting review'),
          Text(
            'Submitted: ${submissionTimeLabel(context, submission['time'])}',
          ),
          Text('Time taken: ${elapsedLabel(submission['elapsed_seconds'])}'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.visibility_off_outlined, color: accent),
            title: Text('Recorded tab switches: $tabSwitches'),
            subtitle: Text(
              released?['final_score'] == null
                  ? 'Tab switches are recorded for context.'
                  : 'Deduction: ${released!['deduction']} · Final marks: ${released['final_score']}',
            ),
          ),
          if (codeLanguages.contains(assignment['kind']))
            Text(
              'Recorded answer pastes: ${submission['paste_count'] ?? 0}',
              style: (submission['paste_count'] as int? ?? 0) > 0
                  ? const TextStyle(color: warning, fontWeight: FontWeight.w800)
                  : null,
            ),
          const SizedBox(height: 12),
          title('Peer similarity review'),
          PeerComparisonList(submissionId: submission['id'] as String),
          Text(
            peer == null
                ? 'No submissions from other students on this assessment.'
                : '${peer['percent']}% highest similarity · ${peer['compared']} peer submissions checked',
          ),
          if (peer?['question'] case final int question)
            Text('Highest overlap · Question $question'),
          if (peer?['student'] != null)
            Text('Closest match: ${peer!['student']}'),
          if (peer != null)
            const Text(
              'Review shared wording or code before drawing a conclusion.',
            ),
          for (final location in rows(peer?['locations'] ?? []))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text("Shared excerpt · Line ${location['line']}"),
              subtitle: SelectableText(location['excerpt'] as String),
            ),
          const SizedBox(height: 14),
          const Text(
            'Submitted answer',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SelectableText(submission['answer'] as String),
          for (final attachment in rows(submission['attachments'] ?? []))
            attachmentControls(attachment),
          const SizedBox(height: 10),
          const Text(
            'Student reflection',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          SelectableText(submission['reflection'] as String),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('Teacher reference and activity'),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(assignment['reference'] as String),
              for (final event in submission['events'] as List)
                ListTile(dense: true, title: Text(event as String)),
            ],
          ),
          const SizedBox(height: 12),
          title('Errors and missing evidence'),
          if (findings.isEmpty && draft['syntax'] == null)
            const Text('No specific issues recorded.'),
          if (draft['syntax'] != null)
            SelectableText(draft['syntax'] as String),
          for (final finding in findings)
            if (finding['issue'] != draft['syntax'])
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(finding['location'] as String),
                subtitle: SelectableText(finding['issue'] as String),
              ),
          if (released != null) ...[
            const SizedBox(height: 12),
            title(
              released['marking'] == 'paper' ? 'Marks by part' : 'Marks by CLO',
            ),
            for (final (index, criterion) in rows(released['rubric']).indexed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(criterion['clo'] as String),
                trailing: Text(
                  "${released['scores'][index]} / ${criterion['points']}",
                ),
              ),
            title('Grading feedback'),
            SelectableText(released['feedback'] as String),
          ],
        ],
      ),
    );
  }
}
