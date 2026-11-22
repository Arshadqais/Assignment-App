import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

typedef Json = Map<String, dynamic>;

Future<Json> api(String route, [Json? body]) async {
  final uri = Uri.base.resolve('/api/$route');
  final response = body == null
      ? await http.get(uri)
      : await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        );
  final result = jsonDecode(response.body) as Json;
  if (response.statusCode != 200) {
    throw Exception(result['error'] ?? 'The request failed.');
  }
  return result;
}

List<Json> rows(Object? value) => List<Json>.from(value as List);

const ink = Color(0xff182630);
const accent = Color(0xff146a59);
const muted = Color(0xff52636b);
const canvas = Color(0xfff3f5f1);
const stroke = Color(0xffdce4de);

void main() => runApp(const AssignmentApp());

class AssignmentApp extends StatelessWidget {
  const AssignmentApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Assignment Studio',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: accent, primary: accent),
      scaffoldBackgroundColor: canvas,
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: ink,
        displayColor: ink,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Color(0xfffbfcfa),
      ),
    ),
    home: const Studio(),
  );
}

class Studio extends StatefulWidget {
  const Studio({super.key});
  @override
  State<Studio> createState() => _StudioState();
}

class _StudioState extends State<Studio> {
  bool teacher = true;
  bool busy = false;
  int tab = 0;
  Json? data;
  String? error;
  String? selected;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    final role = teacher;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await api(role ? 'teacher' : 'student');
      if (mounted && role == teacher) setState(() => data = result);
    } catch (e) {
      if (mounted && role == teacher) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted && role == teacher) setState(() => busy = false);
    }
  }

  void switchRole(bool value) {
    if (teacher == value) return;
    setState(() {
      teacher = value;
      selected = null;
      tab = 0;
      data = null;
    });
    refresh();
  }

  Future<void> done(String message, {int? nextTab}) async {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    setState(() {
      selected = null;
      if (nextTab != null) tab = nextTab;
    });
    await refresh();
  }

  @override
  Widget build(BuildContext context) {
    final assignments = rows(data?['assignments'] ?? []);
    final submissions = rows(data?['submissions'] ?? []);
    final choices = teacher
        ? ['Assignments', 'Create assignment', 'Review queue']
        : ['Assignments', 'My feedback'];
    return Scaffold(
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            child: Row(
              children: [
                const CircleAvatar(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.school_outlined),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Assignment Studio',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: true, label: Text('Teacher')),
                    ButtonSegment(value: false, label: Text('Student')),
                  ],
                  selected: {teacher},
                  onSelectionChanged: (selection) =>
                      switchRole(selection.first),
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 28,
                ),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1050),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          HeroPanel(
                            teacher: teacher,
                            count: assignments.length,
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < choices.length; i++)
                                ChoiceChip(
                                  label: Text(choices[i]),
                                  selected: i == tab,
                                  onSelected: (_) => setState(() {
                                    tab = i;
                                    selected = null;
                                  }),
                                ),
                              IconButton(
                                tooltip: 'Refresh',
                                onPressed: busy ? null : refresh,
                                icon: const Icon(Icons.refresh),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (busy) const LinearProgressIndicator(),
                          if (error != null) Panel(child: Text(error!)),
                          if (teacher && tab == 1)
                            PublishForm(
                              onSaved: () =>
                                  done('Assignment published.', nextTab: 0),
                            ),
                          if (teacher && tab == 2)
                            if (selected == null)
                              if (submissions.isEmpty)
                                const Panel(
                                  child: Text(
                                    'Student submissions will appear here.',
                                  ),
                                )
                              else
                                for (final submission in submissions.reversed)
                                  Panel(
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        submission['title'] as String,
                                      ),
                                      subtitle: Text(
                                        '${submission['student']} · ${submission['released'] == null ? 'Needs review' : 'Released'}',
                                      ),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () => setState(
                                        () => selected =
                                            submission['id'] as String,
                                      ),
                                    ),
                                  )
                            else
                              ReviewForm(
                                key: ValueKey(selected),
                                submission: submissions.firstWhere(
                                  (s) => s['id'] == selected,
                                ),
                                assignment: assignments.firstWhere(
                                  (a) =>
                                      a['id'] ==
                                      submissions.firstWhere(
                                        (s) => s['id'] == selected,
                                      )['assignment'],
                                ),
                                onSaved: () => done('Feedback released.'),
                              ),
                          if (!teacher && tab == 1) const FeedbackLookup(),
                          if (tab == 0)
                            if (!teacher && selected != null)
                              SubmissionForm(
                                key: ValueKey(selected),
                                assignment: assignments.firstWhere(
                                  (a) => a['id'] == selected,
                                ),
                                onSaved: () => done(
                                  'Submitted for teacher review.',
                                  nextTab: 1,
                                ),
                              )
                            else if (data != null && assignments.isEmpty)
                              Panel(
                                child: Text(
                                  teacher
                                      ? 'Create an assignment to get started.'
                                      : 'Your teacher has not published any assignments yet.',
                                ),
                              )
                            else
                              for (final assignment in assignments.reversed)
                                Panel(
                                  child: ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Icon(
                                      assignment['kind'] == 'Python'
                                          ? Icons.code
                                          : Icons.description_outlined,
                                      color: accent,
                                    ),
                                    title: Text(
                                      assignment['title'] as String,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${assignment['kind']} · ${rows(assignment['rubric']).length} CLO criteria',
                                    ),
                                    trailing: teacher
                                        ? null
                                        : const Icon(Icons.arrow_forward),
                                    onTap: teacher
                                        ? null
                                        : () => setState(
                                            () => selected =
                                                assignment['id'] as String,
                                          ),
                                  ),
                                ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class HeroPanel extends StatelessWidget {
  const HeroPanel({super.key, required this.teacher, required this.count});
  final bool teacher;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: const Color(0xff163b35),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          teacher ? 'TEACHER WORKSPACE' : 'STUDENT WORKSPACE',
          style: const TextStyle(
            color: Color(0xffa4d8bd),
            letterSpacing: 2,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          teacher ? 'Classroom assessment' : 'Your assignments',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 34,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '$count published · Local demonstration',
          style: const TextStyle(color: Color(0xffcfddd6)),
        ),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: stroke),
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
}

Widget field(
  String label,
  TextEditingController controller, {
  int lines = 1,
  bool code = false,
  bool number = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextField(
    controller: controller,
    maxLines: lines,
    style: code ? const TextStyle(fontFamily: 'monospace') : null,
    keyboardType: number ? TextInputType.number : TextInputType.text,
    decoration: InputDecoration(
      labelText: label,
      alignLabelWithHint: lines > 1,
    ),
  ),
);

Widget title(String text) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: Text(
    text,
    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
  ),
);

mixin RequestState<T extends StatefulWidget> on State<T> {
  bool pending = false;
  String? issue;

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      pending = true;
      issue = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted)
        setState(() => issue = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => pending = false);
    }
  }

  Widget status() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (pending) const LinearProgressIndicator(),
      if (issue != null)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(issue!, style: const TextStyle(color: Color(0xffa42e37))),
        ),
    ],
  );
}

class CriterionFields {
  final clo = TextEditingController();
  final points = TextEditingController(text: '10');
  final evidence = TextEditingController();

  Json get value => {
    'clo': clo.text,
    'points': int.tryParse(points.text),
    'evidence': evidence.text,
  };

  void dispose() {
    clo.dispose();
    points.dispose();
    evidence.dispose();
  }
}

class PublishForm extends StatefulWidget {
  const PublishForm({super.key, required this.onSaved});
  final Future<void> Function() onSaved;
  @override
  State<PublishForm> createState() => _PublishFormState();
}

class _PublishFormState extends State<PublishForm>
    with RequestState<PublishForm> {
  final name = TextEditingController();
  final prompt = TextEditingController();
  final reference = TextEditingController();
  final criteria = [CriterionFields()];
  String kind = 'Written';

  @override
  void dispose() {
    for (final input in [name, prompt, reference]) {
      input.dispose();
    }
    for (final row in criteria) {
      row.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title('Create assignment'),
        field('Assignment title', name),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            initialValue: kind,
            decoration: const InputDecoration(labelText: 'Assignment type'),
            items: const [
              DropdownMenuItem(
                value: 'Written',
                child: Text('Written or handwritten'),
              ),
              DropdownMenuItem(value: 'Python', child: Text('Python coding')),
            ],
            onChanged: (value) => setState(() => kind = value!),
          ),
        ),
        field('Question or instructions', prompt, lines: 3),
        field('Teacher reference solution', reference, lines: 4),
        title('CLO rubric'),
        for (final row in criteria) ...[
          field('CLO and assessment criterion', row.clo),
          field('Maximum points', row.points, number: true),
          field('Expected evidence phrases, separated by commas', row.evidence),
        ],
        status(),
        Wrap(
          spacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: pending || criteria.length >= 12
                  ? null
                  : () => setState(() => criteria.add(CriterionFields())),
              icon: const Icon(Icons.add),
              label: const Text('Add criterion'),
            ),
            FilledButton(
              onPressed: pending
                  ? null
                  : () => run(() async {
                      await api('publish', {
                        'title': name.text,
                        'prompt': prompt.text,
                        'reference': reference.text,
                        'kind': kind,
                        'rubric': criteria.map((r) => r.value).toList(),
                      });
                      if (mounted) await widget.onSaved();
                    }),
              child: const Text('Publish assignment'),
            ),
          ],
        ),
      ],
    ),
  );
}

class SubmissionForm extends StatefulWidget {
  const SubmissionForm({
    super.key,
    required this.assignment,
    required this.onSaved,
  });
  final Json assignment;
  final Future<void> Function() onSaved;
  @override
  State<SubmissionForm> createState() => _SubmissionFormState();
}

class _SubmissionFormState extends State<SubmissionForm>
    with RequestState<SubmissionForm> {
  final student = TextEditingController();
  final answer = TextEditingController();
  final reflection = TextEditingController();
  final events = <String>[];
  String? diagnostic;
  String? revision;

  @override
  void dispose() {
    for (final field in [student, answer, reflection]) {
      field.dispose();
    }
    super.dispose();
  }

  void record(String action) {
    setState(() {
      if (events.length == 100) events.removeAt(0);
      events.add('${DateTime.now().toUtc().toIso8601String()} · $action');
    });
  }

  void pickImage() {
    final picker = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/png,image/jpeg';
    picker.onChange.listen((_) {
      final file = picker.files?.item(0);
      if (file == null || !mounted) return;
      run(() async {
        if (file.size > 5 * 1024 * 1024)
          throw Exception('Images must be 5 MB or smaller.');
        final bytes = (await file.arrayBuffer().toDart).toDart.asUint8List();
        final result = await api('ocr', {'image': base64Encode(bytes)});
        if (!mounted) return;
        final text = result['text'] as String;
        if (text.trim().isEmpty)
          throw Exception(
            'No text was read. Type the answer or try a clearer image.',
          );
        answer.text = answer.text.trim().isEmpty
            ? text
            : '${answer.text}\n$text';
        record('OCR transcription added');
      });
    });
    picker.click();
  }

  @override
  Widget build(BuildContext context) {
    final coding = widget.assignment['kind'] == 'Python';
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(widget.assignment['title'] as String),
          SelectableText(widget.assignment['prompt'] as String),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final row in rows(widget.assignment['rubric']))
                Chip(label: Text('${row['clo']} · ${row['points']} pts')),
            ],
          ),
          const SizedBox(height: 12),
          field('Student name', student),
          field(
            coding
                ? 'Python source'
                : 'Written answer or corrected transcription',
            answer,
            lines: 9,
            code: coding,
          ),
          Wrap(
            spacing: 8,
            children: [
              if (coding)
                OutlinedButton.icon(
                  onPressed: pending
                      ? null
                      : () => run(() async {
                          final result = await api('check', {
                            'answer': answer.text,
                          });
                          if (!mounted) return;
                          diagnostic =
                              result['diagnostic'] as String? ??
                              'Python syntax check passed.';
                          record('Python syntax checked');
                        }),
                  icon: const Icon(Icons.rule),
                  label: const Text('Check syntax'),
                )
              else
                OutlinedButton.icon(
                  onPressed: pending ? null : pickImage,
                  icon: const Icon(Icons.document_scanner_outlined),
                  label: const Text('Upload photo for OCR'),
                ),
              if (coding)
                OutlinedButton.icon(
                  onPressed: pending
                      ? null
                      : () => run(() async {
                          final result = await api('run', {
                            'answer': answer.text,
                          });
                          if (!mounted) return;
                          diagnostic = result['output'] as String;
                          record(
                            result['ok'] == true
                                ? 'Python run completed'
                                : 'Python run failed',
                          );
                        }),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Run Python'),
                ),
              OutlinedButton(
                onPressed: pending
                    ? null
                    : () {
                        if (answer.text.trim().isEmpty ||
                            revision == answer.text)
                          return;
                        revision = answer.text;
                        record('Revision saved');
                      },
                child: const Text('Record revision'),
              ),
            ],
          ),
          if (diagnostic != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SelectableText(
                diagnostic!,
                style: const TextStyle(fontFamily: 'monospace'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '${events.length} assignment activities recorded',
              style: const TextStyle(color: muted),
            ),
          ),
          field(
            'Explain one change or decision you made',
            reflection,
            lines: 3,
          ),
          status(),
          FilledButton(
            onPressed: pending
                ? null
                : () => run(() async {
                    final result = await api('submit', {
                      'assignment': widget.assignment['id'],
                      'student': student.text,
                      'answer': answer.text,
                      'reflection': reflection.text,
                      'events': events,
                    });
                    web.window.localStorage.setItem(
                      'assignment-feedback-receipt',
                      result['receipt'] as String,
                    );
                    if (mounted) await widget.onSaved();
                  }),
            child: const Text('Submit for review'),
          ),
        ],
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
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('Review · ${widget.submission['student']}'),
          Text('Draft source · ${draft['source']}'),
          Text(
            peer == null
                ? 'Peer similarity · No other submission available'
                : 'Peer similarity · ${peer['percent']}% maximum phrase overlap',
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

class FeedbackLookup extends StatefulWidget {
  const FeedbackLookup({super.key});
  @override
  State<FeedbackLookup> createState() => _FeedbackLookupState();
}

class _FeedbackLookupState extends State<FeedbackLookup>
    with RequestState<FeedbackLookup> {
  final receipt = TextEditingController(
    text: web.window.localStorage.getItem('assignment-feedback-receipt'),
  );
  Json? result;

  @override
  void dispose() {
    receipt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final released = result?['released'] as Json?;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('My feedback'),
          field('Submission receipt', receipt),
          status(),
          OutlinedButton(
            onPressed: pending
                ? null
                : () => run(() async {
                    setState(() => result = null);
                    final response = await api('feedback', {
                      'receipt': receipt.text.trim(),
                    });
                    if (mounted) setState(() => result = response);
                  }),
            child: const Text('Check feedback'),
          ),
          if (result != null) ...[
            const SizedBox(height: 16),
            title(result!['title'] as String),
            if (released == null)
              const Text('Your teacher is reviewing this submission.'),
            if (released != null) ...[
              for (final (index, row) in rows(released['rubric']).indexed)
                Text(
                  '${row['clo']} · ${released['scores'][index]}/${row['points']}',
                ),
              const SizedBox(height: 12),
              SelectableText(released['feedback'] as String),
            ],
          ],
        ],
      ),
    );
  }
}
