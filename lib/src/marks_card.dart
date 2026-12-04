part of '../main.dart';

/// Summarizes a released grade and provides access to detailed feedback.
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
