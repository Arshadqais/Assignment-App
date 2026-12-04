part of '../main.dart';

enum AnswerAnnotation {
  error('Error', Color(0xffa51f35), Color(0xffffedf0)),
  peer('Peer overlap', Color(0xff6336a4), Color(0xfff3ecff)),
  paste('Recorded paste', Color(0xff8e4807), Color(0xfffff2db)),
  comparison('Matched in comparison', Color(0xff006863), Color(0xffd7f4ef));

  const AnswerAnnotation(this.label, this.foreground, this.background);

  final String label;
  final Color foreground;
  final Color background;

  /// Builds a legend badge for one answer annotation.
  Widget badge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: background,
      border: Border.all(color: foreground.withValues(alpha: .35)),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(label, style: TextStyle(color: foreground, fontSize: 12)),
  );
}

/// Numbers the answer lines and highlights diagnostics, matches, and paste locations.
class AnnotatedAnswer extends StatelessWidget {
  const AnnotatedAnswer({
    super.key,
    required this.answer,
    required this.coding,
    required this.syntax,
    required this.findings,
    required this.peerLocations,
    required this.pasteLocations,
    this.comparison = false,
  });

  final String answer;
  final bool coding;
  final String? syntax;
  final List<Json> findings;
  final List<Json> peerLocations;
  final List<Json> pasteLocations;
  final bool comparison;

  // Matches Python and grader line references plus compiler file locations.
  static final _diagnosticLines = RegExp(
    r'\blines?\s+(\d+)(?:\s*[-–]\s*(\d+))?|'
    r'^\s*(?:[^:\n]*[/\\])?(?:main\.cpp|Main\.java|main\.dart):(\d+)(?=[:\s])|'
    r'^\s*(?:[^\n]*[/\\])?Program\.cs\((\d+),\d+\)',
    caseSensitive: false,
    multiLine: true,
  );

  @override
  Widget build(BuildContext context) {
    final lines = answer.split('\n');
    const error = AnswerAnnotation.error;
    final peer = comparison
        ? AnswerAnnotation.comparison
        : AnswerAnnotation.peer;
    const paste = AnswerAnnotation.paste;
    final annotations = <int, Set<AnswerAnnotation>>{};

    void mark(int start, int end, AnswerAnnotation annotation) {
      for (var line = start; line <= end.clamp(0, lines.length); line++) {
        (annotations[line] ??= {}).add(annotation);
      }
    }

    for (final label in [
      if (syntax != null) syntax!,
      for (final finding in findings) finding['location'] as String,
    ]) {
      for (final match in _diagnosticLines.allMatches(label)) {
        final start = int.tryParse(match[1] ?? match[3] ?? match[4] ?? '');
        if (start != null && start >= 1 && start <= lines.length) {
          mark(start, int.tryParse(match[2] ?? '') ?? start, error);
        }
      }
    }

    for (final (locations, annotation) in [
      (peerLocations, peer),
      (pasteLocations, paste),
    ]) {
      for (final location in locations) {
        if (location['line'] case final int start when start >= 1) {
          mark(start, location['end_line'] as int? ?? start, annotation);
        }
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            coding ? 'Submitted code' : 'Submitted answer',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final item in [error, peer, paste]) item.badge(),
            ],
          ),
          const SizedBox(height: 8),
          SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, line) in lines.indexed)
                  Container(
                    color: annotations[index + 1]?.first.background,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(color: Colors.black54),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                line.isEmpty ? ' ' : line,
                                style: coding
                                    ? const TextStyle(fontFamily: 'monospace')
                                    : null,
                              ),
                              if (annotations[index + 1]
                                  case final Set<AnswerAnnotation> tags)
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    for (final tag in tags) tag.badge(),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
