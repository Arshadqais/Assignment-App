part of '../main.dart';

const _compareColor = Color(0xff006863);

/// Lists other submissions ranked by overlap with the selected submission.
class PeerComparisonList extends StatefulWidget {
  const PeerComparisonList({super.key, required this.submissionId});

  final String submissionId;

  @override
  State<PeerComparisonList> createState() => _PeerComparisonListState();
}

/// Retains the peer-list request and displays its results or errors.
class _PeerComparisonListState extends State<PeerComparisonList> {
  String get route => 'peer-comparisons/${widget.submissionId}';
  late Future<Json> peers = api(route);

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: peers,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return TextButton.icon(
          onPressed: () => setState(() => peers = api(route)),
          icon: const Icon(Icons.refresh),
          label: const Text('Retry loading submissions'),
        );
      }
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final entries = rows(snapshot.data!['peers']);
      if (entries.isEmpty) return const SizedBox.shrink();
      return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        leading: const Icon(Icons.compare_arrows, color: _compareColor),
        title: Text('Compare submissions (${entries.length})'),
        children: [
          for (final peer in entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(peer['student'] as String),
              subtitle: Text(
                "${peer['percent']}% highest overlap · ${submissionTimeLabel(context, peer['time'])}",
              ),
              trailing: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: _compareColor),
                onPressed: () {
                  final comparison = api('$route/${peer['id']}');
                  showDialog<void>(
                    context: context,
                    builder: (_) =>
                        PeerComparisonDialog(comparison: comparison),
                  );
                },
                child: const Text('Compare'),
              ),
            ),
        ],
      );
    },
  );
}

/// Shows question-level overlap and the two answers for a selected pair.
class PeerComparisonDialog extends StatelessWidget {
  const PeerComparisonDialog({super.key, required this.comparison});

  final Future<Json> comparison;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Compare submissions'),
    scrollable: true,
    content: SizedBox(
      width: 900,
      child: FutureBuilder<Json>(
        future: comparison,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Text(snapshot.error.toString());
          if (!snapshot.hasData) return const LinearProgressIndicator();
          final data = snapshot.data!;
          final questions = rows(data['questions']);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                data['title'] as String,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Text(
                'Teal highlights wording or code shared by these two submissions.',
              ),
              for (final question in questions)
                ExpansionTile(
                  initiallyExpanded: questions.length == 1,
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    "Question ${question['question']} · ${question['percent']}% overlap",
                  ),
                  children: [
                    Builder(
                      builder: (context) {
                        final sides = [
                          for (final (name, side) in [
                            (data['student'], 'left'),
                            (data['peer'], 'right'),
                          ])
                            _ComparisonSide(
                              name: name as String,
                              data: question[side] as Json,
                              coding: codeLanguages.contains(data['kind']),
                            ),
                        ];
                        if (MediaQuery.sizeOf(context).width < 760) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: sides,
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: sides[0]),
                            const SizedBox(width: 16),
                            Expanded(child: sides[1]),
                          ],
                        );
                      },
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
    ],
  );
}

/// Labels and renders one answer in the comparison dialog.
class _ComparisonSide extends StatelessWidget {
  const _ComparisonSide({
    required this.name,
    required this.data,
    required this.coding,
  });

  final String name;
  final Json data;
  final bool coding;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(name, style: Theme.of(context).textTheme.titleSmall),
      AnnotatedAnswer(
        answer: data['answer'] as String,
        coding: coding,
        syntax: data['syntax'] as String?,
        findings: rows(data['findings']),
        peerLocations: rows(data['matches']),
        pasteLocations: rows(data['paste_locations']),
        comparison: true,
      ),
    ],
  );
}
