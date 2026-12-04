part of '../main.dart';

/// Combines the annotated answer with rubric findings, peer overlap, and paste evidence.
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
