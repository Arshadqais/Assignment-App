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
      flagged: pastes > 0,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          pastes > 0 ? Icons.flag_outlined : Icons.assignment_outlined,
          color: pastes > 0 ? warning : accent,
        ),
        title: Text(submission['title'] as String),
        subtitle: Text(
          "${submission['student']} · ${submission['released'] == null ? 'Legacy submission' : 'Graded'}"
          "${pastes > 0 ? ' · Code pasted ($pastes)' : ''}",
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

/// Shows the teacher a submitted answer, its grading results, and peer comparisons.
class SubmissionReport extends StatelessWidget {
  const SubmissionReport({
    super.key,
    required this.submission,
    required this.assignment,
  });

  final Json submission;
  final Json assignment;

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
          Text('Grading method: ${released?['source'] ?? draft['source']}'),
          if (matchPercent != null)
            Text('Reference and rubric match: $matchPercent%'),
          if (released == null)
            const Text('Historical submission · No released grade'),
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
                  ? '1 mark per switch, limited to the earned marks.'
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
          title('Plagiarism review'),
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
