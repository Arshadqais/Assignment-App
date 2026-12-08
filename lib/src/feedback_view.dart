part of '../main.dart';

/// Lets students filter submissions and read their released feedback.
class FeedbackView extends StatefulWidget {
  const FeedbackView({
    super.key,
    required this.submissions,
    required this.selected,
    required this.onSelect,
  });

  final List<Json> submissions;
  final Json? selected;
  final ValueChanged<String> onSelect;

  @override
  State<FeedbackView> createState() => _FeedbackViewState();
}

/// Tracks the selected filter and displays the submission list or selected grade.
class _FeedbackViewState extends State<FeedbackView> {
  int filter = 0;

  String date(BuildContext context, Json row) {
    final date = DateTime.parse(row['time'] as String).toLocal();
    final locale = MaterialLocalizations.of(context);
    return '${locale.formatShortDate(date)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final reviewed = widget.submissions
        .where((row) => row['released'] != null)
        .length;
    final pending = widget.submissions.length - reviewed;
    if (selected == null) {
      final items = widget.submissions.reversed.where(
        (row) => switch (filter) {
          1 => row['released'] != null,
          2 => row['released'] == null,
          _ => true,
        },
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title('My feedback'),
          const Text('See your automatic grades and feedback.'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final (index, label) in [
                'All (${widget.submissions.length})',
                'Reviewed ($reviewed)',
                'Pending ($pending)',
              ].indexed)
                ChoiceChip(
                  label: Text(label),
                  selected: filter == index,
                  onSelected: (_) => setState(() => filter = index),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            const Panel(child: Text('No submissions to show.')),
          for (final row in items)
            Panel(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined, color: accent),
                title: Text(
                  row['title'] as String,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('Submitted ${date(context, row)}'),
                trailing: StatusPill(
                  row['released'] == null
                      ? 'No released grade'
                      : 'Feedback released',
                  pending: row['released'] == null,
                ),
                onTap: () => widget.onSelect(row['id'] as String),
              ),
            ),
        ],
      );
    }
    final release = selected['released'] as Json?;
    final criteria = rows(release?['rubric'] ?? []);
    final scores = List<int>.from(release?['scores'] as List? ?? []);
    final total = scores.fold(0, (sum, score) => sum + score);
    final tabSwitches = release?['tab_switches'] as int? ?? 0;
    final deduction = release?['deduction'] as int? ?? 0;
    final finalScore = release?['final_score'] as int? ?? total;
    final maximum = criteria.fold(
      0,
      (sum, criterion) => sum + (criterion['points'] as int),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.description_outlined, color: accent),
            title: Text(
              selected['title'] as String,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text('Submitted ${date(context, selected)}'),
            trailing: StatusPill(
              release == null ? 'No released grade' : 'Feedback released',
              pending: release == null,
            ),
          ),
        ),
        if (release == null) ...[
          const Panel(
            child: ListTile(
              leading: Icon(Icons.check_circle, color: accent),
              title: Text('Submission received'),
              subtitle: Text(
                'This historical submission has no released grade.',
              ),
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Submission receipt'),
                SelectableText(selected['id'] as String),
              ],
            ),
          ),
        ] else ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    title(
                      release['marking'] == 'paper'
                          ? 'Marks by part'
                          : 'Marks by CLO',
                    ),
                    Text(
                      'Final: $finalScore / $maximum',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: marksColor(
                          maximum == 0 ? 0 : finalScore / maximum,
                        ),
                      ),
                    ),
                  ],
                ),
                if (release['match_percent'] != null)
                  Text(
                    "Reference and rubric match: ${release['match_percent']}%",
                  ),
                if (release['source'] != null)
                  Text("Grading method: ${release['source']}"),
                for (final (index, row) in criteria.indexed)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(row['clo'] as String),
                    trailing: Text('${scores[index]} / ${row['points']}'),
                  ),
                if (tabSwitches > 0)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('Tab switch deduction ($tabSwitches recorded)'),
                    trailing: Text('−$deduction'),
                  ),
              ],
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Grading feedback'),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xffe3f6ec),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(release['feedback'] as String),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
