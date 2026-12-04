part of '../main.dart';

/// Renders detailed marks or question-by-question feedback after loading the submission.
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
