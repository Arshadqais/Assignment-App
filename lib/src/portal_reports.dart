part of '../main.dart';

enum PortalReport { summary, marks }

class PortalDrawer extends StatelessWidget {
  const PortalDrawer({
    super.key,
    required this.user,
    required this.onClasses,
    required this.onFeedback,
    required this.onReport,
    required this.onSignOut,
  });

  final Json user;
  final VoidCallback onClasses;
  final VoidCallback onFeedback;
  final ValueChanged<PortalReport> onReport;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => Drawer(
    child: SafeArea(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(gradient: headerGradient),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Icon(
                  Icons.school_outlined,
                  color: Colors.white,
                  size: 30,
                ),
                const SizedBox(height: 10),
                Text(
                  user['name'] as String,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  user['role'] == 'teacher'
                      ? 'Teacher portal'
                      : 'Student portal',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text('Classes'),
            onTap: onClasses,
          ),
          ListTile(
            leading: const Icon(Icons.event_note_outlined),
            title: const Text('Assessment summary'),
            onTap: () => onReport(PortalReport.summary),
          ),
          ListTile(
            leading: const Icon(Icons.bar_chart_outlined),
            title: const Text('Marks'),
            onTap: () => onReport(PortalReport.marks),
          ),
          ListTile(
            leading: const Icon(Icons.fact_check_outlined),
            title: Text(
              user['role'] == 'teacher' ? 'Submission reports' : 'My feedback',
            ),
            onTap: onFeedback,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Sign out'),
            onTap: onSignOut,
          ),
        ],
      ),
    ),
  );
}

String submissionTimeLabel(BuildContext context, Object? value) {
  final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
  if (date == null) return 'Unavailable';
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatFullDate(date)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date))} ${date.timeZoneName}';
}

String elapsedLabel(Object? value) {
  if (value is! int) return 'Unavailable';
  final duration = Duration(seconds: value);
  if (duration.inHours > 0)
    return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m ${value % 60}s';
  return '${duration.inMinutes}m ${value % 60}s';
}

class PortalReportView extends StatelessWidget {
  const PortalReportView({
    super.key,
    required this.report,
    required this.data,
    required this.teacher,
  });
  final PortalReport report;
  final Json data;
  final bool teacher;

  @override
  Widget build(BuildContext context) {
    final classes = {
      for (final room in rows(data['classes'] ?? [])) room['id']: room['name'],
    };
    final assessments = rows(data['assignments'] ?? []);
    final byId = {
      for (final assessment in assessments) assessment['id']: assessment,
    };
    final submissions = rows(data['submissions'] ?? []);
    final released = submissions
        .where((row) => row['released'] != null)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(report == PortalReport.summary ? 'Assessment summary' : 'Marks'),
        if (report == PortalReport.summary) ...[
          if (assessments.isEmpty)
            const Panel(child: Text('No assignments or quizzes available.')),
          for (final assessment in assessments.reversed)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title(assessment['title'] as String),
                  Text(
                    "${classes[assessment['class_id']]} · ${assessment['kind']}",
                  ),
                  Text(
                    "Published: ${submissionTimeLabel(context, assessment['published_at'])}",
                  ),
                  Text('Due: ${assessmentDeadlineLabel(context, assessment)}'),
                  for (final submission
                      in submissions
                          .where((row) => row['assignment'] == assessment['id'])
                          .toList()
                          .reversed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(
                        teacher
                            ? submission['student'] as String
                            : submission['released'] == null
                            ? 'Submitted · No released grade'
                            : 'Submitted · Reviewed',
                      ),
                      subtitle: Text(
                        '${submissionTimeLabel(context, submission['time'])}\nTime taken: ${elapsedLabel(submission['elapsed_seconds'])}',
                      ),
                    ),
                ],
              ),
            ),
        ] else ...[
          if (released.isEmpty)
            const Panel(child: Text('Released marks will appear here.')),
          for (final submission in released.reversed)
            MarksCard(
              key: ValueKey(submission['id']),
              submission: submission,
              className:
                  classes[byId[submission['assignment']]?['class_id']]
                      as String?,
              teacher: teacher,
            ),
        ],
      ],
    );
  }
}

class MarksCard extends StatelessWidget {
  const MarksCard({
    super.key,
    required this.submission,
    required this.className,
    required this.teacher,
  });
  final Json submission;
  final String? className;
  final bool teacher;

  @override
  Widget build(BuildContext context) {
    final grade = submission['released'] as Json;
    final criteria = rows(grade['rubric']);
    final scores = (grade['scores'] as List).cast<int>();
    final raw = scores.fold(0, (total, score) => total + score);
    final score = grade['final_score'] as int? ?? raw;
    final maximum = criteria.fold(
      0,
      (total, row) => total + (row['points'] as int),
    );
    final fraction = maximum == 0 ? 0.0 : (score / maximum).clamp(0.0, 1.0);
    final passed = fraction >= .5;
    final color = marksColor(fraction);
    final parts = [
      if (className case final String name) name,
      if (teacher) submission['student'] as String,
    ];
    final percent = (fraction * 100).toStringAsFixed(fraction == 1 ? 0 : 1);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(submission['title'] as String),
          if (parts.isNotEmpty) Text(parts.join(' · ')),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '$percent% · $score / $maximum · ${passed ? 'Passed' : 'Failed'}',
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.rate_review_outlined),
                label: const Text('Feedback'),
                onPressed: () {
                  final details = api('mark-details/${submission['id']}');
                  showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      scrollable: true,
                      title: Text("${submission['title']} · Feedback"),
                      content: SizedBox(
                        width: 680,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final (index, row) in criteria.indexed)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(row['clo'] as String),
                                trailing: Text(
                                  "${scores[index]} / ${row['points']}",
                                ),
                              ),
                            if (grade['deduction'] case final int deduction
                                when deduction > 0)
                              Text('Tab switch deduction · −$deduction marks'),
                            MarksDetails(
                              details: details,
                              showCoverage:
                                  grade['reference_coverage_percent'] == null,
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 7),
          LinearProgressIndicator(
            value: fraction,
            color: color,
            backgroundColor: color.withValues(alpha: .13),
            minHeight: 9,
            borderRadius: BorderRadius.circular(6),
            semanticsLabel: 'Final marks',
            semanticsValue: '$percent percent',
          ),
          const SizedBox(height: 6),
          if (grade['match_percent'] case final num match)
            Text('Reference and rubric score before deductions: $match%'),
          if (grade['reference_coverage_percent'] case final num coverage)
            Text('Teacher solution term coverage: $coverage%'),
          if (grade['feedback'] case final String feedback) ...[
            const SizedBox(height: 8),
            Text(
              'Grading feedback',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            SelectableText(feedback),
          ],
        ],
      ),
    );
  }
}

class MarksDetails extends StatelessWidget {
  const MarksDetails({
    super.key,
    required this.details,
    required this.showCoverage,
  });

  final Future<Json> details;
  final bool showCoverage;

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: details,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return Text(snapshot.error.toString().replaceFirst('Exception: ', ''));
      }
      final data = snapshot.data;
      if (data == null) return const LinearProgressIndicator();
      final questions = rows(data['questions'] ?? []);
      if (questions.isEmpty) {
        return AnswerFeedback(data: data, showCoverage: showCoverage);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text("Assignment paste events: ${data['paste_count']}"),
          for (final (index, question) in questions.indexed)
            ExpansionTile(
              title: Text('Question ${index + 1} feedback'),
              children: [AnswerFeedback(data: question, showCoverage: true)],
            ),
        ],
      );
    },
  );
}

class AnswerFeedback extends StatelessWidget {
  const AnswerFeedback({
    super.key,
    required this.data,
    required this.showCoverage,
  });

  final Json data;
  final bool showCoverage;

  @override
  Widget build(BuildContext context) {
    final findings = rows(data['findings']);
    final syntax = data['syntax'] as String?;
    final similarity = data['similarity'] as Json?;
    final pastes = data['paste_count'] as int?;
    final pasteLocations = rows(data['paste_locations']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showCoverage && data['reference_coverage_percent'] is num)
          Text(
            "Teacher solution term coverage: ${data['reference_coverage_percent']}%",
          ),
        if (data['answer'] case final String answer)
          AnnotatedAnswer(
            answer: answer,
            coding: codeLanguages.contains(data['kind']),
            syntax: syntax,
            findings: findings,
            peerLocations: rows(similarity?['locations'] ?? []),
            pasteLocations: pasteLocations,
          ),
        FindingsSection(
          label: 'Errors and missing evidence',
          icon: Icons.error_outline,
          foreground: const Color(0xffa51f35),
          background: const Color(0xffffedf0),
          children: [
            if (syntax != null) SelectableText(syntax),
            if (findings.isEmpty && syntax == null)
              const Text('No specific errors recorded.'),
            for (final finding in findings)
              if (finding['issue'] != syntax)
                FindingExcerpt(
                  location: finding['location'] as String,
                  excerpt: finding['issue'] as String,
                ),
          ],
        ),
        FindingsSection(
          label: 'Peer similarity and possible copying',
          icon: Icons.compare_arrows,
          foreground: const Color(0xff6336a4),
          background: const Color(0xfff3ecff),
          children: [
            if (similarity == null)
              const Text('No other submissions for this assessment.')
            else ...[
              Text(
                "${similarity['percent']}% highest overlap · ${similarity['compared']} submissions checked",
              ),
              if (similarity['student'] case final String student)
                Text('Closest peer: $student'),
              for (final location in rows(similarity['locations']))
                FindingExcerpt(
                  location: "Line ${location['line']}",
                  excerpt: location['excerpt'] as String,
                ),
              const Text(
                'Shared wording or code is a signal for teacher review. The similarity score does not deduct marks.',
              ),
            ],
          ],
        ),
        FindingsSection(
          label: 'Recorded answer pastes',
          icon: Icons.content_paste,
          foreground: const Color(0xff8e4807),
          background: const Color(0xfffff2db),
          children: [
            if (pastes == null && pasteLocations.isEmpty)
              const Text('No paste excerpts located in this answer.'),
            if (pastes != null)
              Text(
                pastes == 0
                    ? 'No answer pastes recorded.'
                    : 'Paste events: $pastes',
              ),
            for (final location in pasteLocations)
              FindingExcerpt(
                location: location['line'] == location['end_line']
                    ? "Line ${location['line']}"
                    : "Lines ${location['line']}–${location['end_line']}",
                excerpt: location['excerpt'] as String,
              ),
            if (pastes != null && pastes > 0 && pasteLocations.isEmpty)
              const Text(
                'Paste locations are unavailable for this submission.',
              ),
          ],
        ),
      ],
    );
  }
}

class FindingsSection extends StatelessWidget {
  const FindingsSection({
    super.key,
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
    required this.children,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: foreground.withValues(alpha: .25)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: foreground, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );
}

class FindingExcerpt extends StatelessWidget {
  const FindingExcerpt({
    super.key,
    required this.location,
    required this.excerpt,
  });
  final String location;
  final String excerpt;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(location, style: const TextStyle(fontWeight: FontWeight.w700)),
        SelectableText(excerpt),
      ],
    ),
  );
}
