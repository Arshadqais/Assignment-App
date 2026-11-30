import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
const accent = Color(0xff08724f);
const muted = Color(0xff52636b);
const canvas = Color(0xfff5f8f8);
const codeLanguages = ['Python', 'C++', 'Java', 'C#', 'Dart'];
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
  Json? user;
  Json? data;
  String? portal;
  String? classroom;
  String? selected;
  String? error;
  int tab = -1;
  bool restoring = true;
  bool busy = false;
  int request = 0;

  bool get teacher => user?['role'] == 'teacher';

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      final session = await api('session');
      if (mounted && session['user'] != null) {
        await signedIn(session['user'] as Json);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => restoring = false);
    }
  }

  Future<void> signedIn(Json account) async {
    setState(() {
      user = account;
      error = null;
    });
    await refresh();
  }

  Future<void> signOut() async {
    try {
      await api('logout', {});
      if (!mounted) return;
      request++;
      setState(() {
        user = data = null;
        portal = classroom = selected = error = null;
        tab = -1;
        busy = false;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> refresh({String? selectClass}) async {
    final current = ++request;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await api('workspace');
      if (!mounted || request != current) return;
      final classes = rows(result['classes']);
      final wanted = selectClass ?? classroom;
      setState(() {
        data = result;
        classroom = classes.any((c) => c['id'] == wanted)
            ? wanted
            : classes.firstOrNull?['id'] as String?;
      });
    } catch (e) {
      if (mounted && request == current) {
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted && request == current) setState(() => busy = false);
    }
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

  void openClassDialog([Json? details]) {
    showDialog<void>(
      context: context,
      builder: (context) => ClassDialog(
        teacher: teacher,
        details: details,
        onSaved: (id) {
          setState(() {
            selected = null;
          });
          return refresh(selectClass: id);
        },
      ),
    );
  }

  Widget portalTile(String role, IconData icon, String description) => Card(
    color: role == 'student' ? const Color(0xffe9f7f3) : Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: stroke),
      borderRadius: BorderRadius.circular(14),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      leading: Icon(icon, color: accent, size: 36),
      title: Text(
        role == 'student' ? 'Student portal' : 'Teacher portal',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
      ),
      subtitle: Text(description),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => setState(() => portal = role),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final classes = rows(data?['classes'] ?? []);
    final currentClass = classes.where((c) => c['id'] == classroom).firstOrNull;
    final assignments = rows(
      data?['assignments'] ?? [],
    ).where((a) => a['class_id'] == classroom).toList();
    final assignmentIds = assignments.map((a) => a['id']).toSet();
    final submissions = rows(
      data?['submissions'] ?? [],
    ).where((s) => assignmentIds.contains(s['assignment'])).toList();
    final assignment = assignments
        .where((a) => a['id'] == selected)
        .firstOrNull;
    final submission = submissions
        .where((s) => s['id'] == selected)
        .firstOrNull;
    final labels = teacher
        ? const ['Dashboard', 'Assignments', 'Create', 'Review']
        : const ['Dashboard', 'Assignments', 'My feedback'];
    final icons = teacher
        ? const [
            Icons.dashboard_outlined,
            Icons.assignment_outlined,
            Icons.add_circle_outline,
            Icons.fact_check_outlined,
          ]
        : const [
            Icons.dashboard_outlined,
            Icons.assignment_outlined,
            Icons.chat_bubble_outline,
          ];

    return Scaffold(
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xff075b4f),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xff00574e), Color(0xff137c55)],
            ),
          ),
        ),
        leading: selected != null || (user == null && portal != null)
            ? BackButton(
                onPressed: () => setState(() {
                  selected = null;
                  if (user == null) portal = null;
                }),
              )
            : const Icon(Icons.school_outlined),
        title: const Text(
          'Assignment Studio',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (user != null)
            PopupMenuButton<String>(
              tooltip: 'Account',
              icon: const Icon(Icons.account_circle_outlined),
              onSelected: (_) => signOut(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  enabled: false,
                  child: Text(user!['name'] as String),
                ),
                const PopupMenuItem(value: 'logout', child: Text('Sign out')),
              ],
            ),
        ],
      ),
      bottomNavigationBar: user == null
          ? null
          : BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              currentIndex: tab + 1,
              selectedItemColor: accent,
              onTap: (index) => setState(() {
                tab = index - 1;
                selected = null;
              }),
              items: [
                for (final (index, label) in labels.indexed)
                  BottomNavigationBarItem(
                    icon: Icon(icons[index]),
                    label: label,
                  ),
              ],
            ),
      body: restoring
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: user == null ? () async {} : refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: user == null ? 540 : 760,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (error != null) Panel(child: Text(error!)),
                          if (user == null) ...[
                            if (portal == null) ...[
                              const StudioBanner(
                                heading: 'Welcome to\nAssignment Studio',
                                caption:
                                    'A classroom assessment platform\nfor programming and written tasks.',
                                welcome: true,
                              ),
                              const SizedBox(height: 12),
                              portalTile(
                                'student',
                                Icons.person_outline,
                                'View assignments, submit your work, and check feedback.',
                              ),
                              portalTile(
                                'teacher',
                                Icons.groups_outlined,
                                'Create classes and assignments, review work, and release feedback.',
                              ),
                            ] else
                              AuthForm(
                                key: ValueKey(portal),
                                role: portal!,
                                onSignedIn: signedIn,
                              ),
                          ] else ...[
                            if (selected == null) ...[
                              StudioBanner(
                                heading: 'Hi, ${user!['name']}',
                                caption: tab == -1 || currentClass == null
                                    ? (teacher
                                          ? 'Teacher portal'
                                          : 'Student portal')
                                    : 'Class: ${currentClass['name']}',
                              ),
                              const SizedBox(height: 12),
                              if (tab == -1)
                                ClassDashboard(
                                  teacher: teacher,
                                  classes: classes,
                                  studentCount:
                                      data?['student_count'] as int? ?? 0,
                                  loading: busy && data == null,
                                  onAdd: openClassDialog,
                                  onEdit: openClassDialog,
                                  onOpen: (id) => setState(() {
                                    classroom = id;
                                    tab = 0;
                                  }),
                                )
                              else
                                Panel(
                                  child: Wrap(
                                    spacing: 12,
                                    runSpacing: 10,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (classes.isNotEmpty)
                                        SizedBox(
                                          width: 250,
                                          child:
                                              DropdownButtonFormField<String>(
                                                key: ValueKey(classroom),
                                                initialValue: classroom,
                                                isExpanded: true,
                                                decoration:
                                                    const InputDecoration(
                                                      labelText: 'Class',
                                                    ),
                                                items: [
                                                  for (final c in classes)
                                                    DropdownMenuItem(
                                                      value: c['id'] as String,
                                                      child: Text(
                                                        c['name'] as String,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                ],
                                                onChanged: (id) => setState(() {
                                                  classroom = id;
                                                  selected = null;
                                                }),
                                              ),
                                        ),
                                      if (teacher && currentClass != null)
                                        OutlinedButton.icon(
                                          icon: const Icon(
                                            Icons.copy,
                                            size: 18,
                                          ),
                                          label: Text(
                                            'Code: ${currentClass['code']}',
                                          ),
                                          onPressed: () async {
                                            await Clipboard.setData(
                                              ClipboardData(
                                                text:
                                                    currentClass['code']
                                                        as String,
                                              ),
                                            );
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Class code copied.',
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                        ),
                                      FilledButton.icon(
                                        icon: const Icon(Icons.add),
                                        label: Text(
                                          teacher
                                              ? 'Create class'
                                              : 'Join class',
                                        ),
                                        onPressed: openClassDialog,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                            if (busy) const LinearProgressIndicator(),
                            if (tab != -1 && classroom == null && !busy)
                              Panel(
                                child: Text(
                                  teacher
                                      ? 'Create a class to publish your first assignment.'
                                      : 'Enter the class code from your teacher to see assignments.',
                                ),
                              ),
                            if (classroom != null && tab == 0)
                              if (assignment != null && !teacher)
                                SubmissionForm(
                                  key: ValueKey(assignment['id']),
                                  studentId: user!['id'] as String,
                                  assignment: assignment,
                                  onSaved: () => done(
                                    'Submitted for teacher review.',
                                    nextTab: 1,
                                  ),
                                )
                              else ...[
                                title(
                                  teacher
                                      ? 'Class assignments'
                                      : 'My assignments',
                                ),
                                if (assignments.isEmpty)
                                  const Panel(
                                    child: Text(
                                      'No assignments have been published in this class.',
                                    ),
                                  ),
                                for (final row in assignments.reversed)
                                  assignmentTile(
                                    row,
                                    status: teacher
                                        ? 'Published'
                                        : submissions.any(
                                            (s) => s['assignment'] == row['id'],
                                          )
                                        ? 'Submitted'
                                        : 'Open',
                                    onTap: teacher
                                        ? null
                                        : () => setState(
                                            () =>
                                                selected = row['id'] as String,
                                          ),
                                  ),
                              ],
                            if (classroom != null && teacher && tab == 1)
                              PublishForm(
                                key: ValueKey(classroom),
                                classroom: classroom!,
                                onSaved: () =>
                                    done('Assignment published.', nextTab: 0),
                              ),
                            if (classroom != null && teacher && tab == 2)
                              if (submission != null)
                                ReviewForm(
                                  key: ValueKey(submission['id']),
                                  submission: submission,
                                  assignment: assignments.firstWhere(
                                    (a) => a['id'] == submission['assignment'],
                                  ),
                                  onSaved: () => done('Feedback released.'),
                                )
                              else ...[
                                title('Review queue'),
                                if (submissions.isEmpty)
                                  const Panel(
                                    child: Text(
                                      'Student submissions will appear here.',
                                    ),
                                  ),
                                for (final row in submissions.reversed)
                                  Panel(
                                    child: ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        Icons.assignment_outlined,
                                        color: accent,
                                      ),
                                      title: Text(row['title'] as String),
                                      subtitle: Text(
                                        '${row['student']} · ${row['released'] == null ? 'Needs review' : 'Released'}',
                                      ),
                                      trailing: const Icon(Icons.chevron_right),
                                      onTap: () => setState(
                                        () => selected = row['id'] as String,
                                      ),
                                    ),
                                  ),
                              ],
                            if (classroom != null && !teacher && tab == 1)
                              FeedbackView(
                                key: ValueKey(classroom),
                                submissions: submissions,
                                selected: submission,
                                onSelect: (id) => setState(() => selected = id),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

Widget assignmentTile(
  Json assignment, {
  required String status,
  VoidCallback? onTap,
}) => Panel(
  child: ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      codeLanguages.contains(assignment['kind'])
          ? Icons.code
          : Icons.description_outlined,
      color: accent,
    ),
    title: Text(
      assignment['title'] as String,
      style: const TextStyle(fontWeight: FontWeight.w800),
    ),
    subtitle: Text(
      rows(assignment['rubric']).map((row) => row['clo']).join(', '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusPill(status),
        if (onTap != null) const Icon(Icons.chevron_right),
      ],
    ),
    onTap: onTap,
  ),
);

class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.pending = false});
  final String label;
  final bool pending;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: pending ? const Color(0xffffecac) : const Color(0xffcef2de),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: pending ? ink : const Color(0xff075b36),
      ),
    ),
  );
}

class StudioBanner extends StatelessWidget {
  const StudioBanner({
    super.key,
    required this.heading,
    required this.caption,
    this.welcome = false,
  });
  final String heading;
  final String caption;
  final bool welcome;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(14),
    child: Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: BannerPaint())),
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 22,
            vertical: welcome ? 34 : 20,
          ),
          child: Column(
            crossAxisAlignment: welcome
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: Text(
                  heading,
                  textAlign: welcome ? TextAlign.center : TextAlign.start,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: welcome ? 34 : 24,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                caption,
                textAlign: welcome ? TextAlign.center : TextAlign.start,
                style: const TextStyle(color: Colors.white, fontSize: 15),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class BannerPaint extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff006256), Color(0xff17945e), Color(0xff41be83)],
        ).createShader(rect),
    );
    final wave = Path()
      ..moveTo(0, size.height * .88)
      ..cubicTo(
        size.width * .30,
        size.height * .60,
        size.width * .65,
        size.height * 1.12,
        size.width,
        size.height * .61,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(wave, Paint()..color = const Color(0x307ef1bd));
  }

  @override
  bool shouldRepaint(covariant BannerPaint oldDelegate) => false;
}

class AuthForm extends StatefulWidget {
  const AuthForm({super.key, required this.role, required this.onSignedIn});
  final String role;
  final Future<void> Function(Json) onSignedIn;

  @override
  State<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends State<AuthForm> with RequestState<AuthForm> {
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool register = false;

  @override
  void dispose() {
    for (final controller in [name, email, password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> submit() => run(() async {
    final response = await api(register ? 'register' : 'login', {
      'role': widget.role,
      'email': email.text.trim(),
      'password': password.text,
      if (register) 'name': name.text,
    });
    if (mounted) await widget.onSignedIn(response['user'] as Json);
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      StudioBanner(
        heading: widget.role == 'teacher' ? 'Teacher portal' : 'Student portal',
        caption: register
            ? 'Create your Assignment Studio account.'
            : 'Sign in to your Assignment Studio account.',
      ),
      const SizedBox(height: 12),
      Panel(
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Sign in')),
                  ButtonSegment(value: true, label: Text('Create account')),
                ],
                selected: {register},
                onSelectionChanged: pending
                    ? null
                    : (values) => setState(() {
                        register = values.single;
                        issue = null;
                      }),
              ),
              const SizedBox(height: 16),
              if (register) field('Full name', name),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'Email address'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                autofillHints: [
                  register ? AutofillHints.newPassword : AutofillHints.password,
                ],
                decoration: InputDecoration(
                  labelText: 'Password',
                  helperText: register ? 'At least 8 characters' : null,
                ),
                onSubmitted: pending ? null : (_) => submit(),
              ),
              const SizedBox(height: 12),
              status(),
              FilledButton(
                onPressed: pending ? null : submit,
                child: Text(register ? 'Create account' : 'Sign in'),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

String classDeadlineLabel(BuildContext context, String? value) {
  final deadline = DateTime.tryParse(value ?? '');
  return deadline == null
      ? 'No deadline set'
      : MaterialLocalizations.of(context).formatFullDate(deadline);
}

class ClassDashboard extends StatelessWidget {
  const ClassDashboard({
    super.key,
    required this.teacher,
    required this.classes,
    required this.studentCount,
    required this.loading,
    required this.onAdd,
    required this.onEdit,
    required this.onOpen,
  });

  final bool teacher;
  final List<Json> classes;
  final int studentCount;
  final bool loading;
  final VoidCallback onAdd;
  final ValueChanged<Json> onEdit;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final byDeadline = [...classes]
      ..sort(
        (a, b) => (a['deadline'] as String? ?? '9999-12-31').compareTo(
          b['deadline'] as String? ?? '9999-12-31',
        ),
      );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        title(teacher ? 'Teacher dashboard' : 'Student dashboard'),
        if (teacher && !loading)
          Row(
            children: [
              Expanded(
                child: metric(Icons.school_outlined, 'Classes', classes.length),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: metric(
                  Icons.groups_outlined,
                  'Unique students',
                  studentCount,
                ),
              ),
            ],
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          children: [
            title('My classes'),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(teacher ? 'Create class' : 'Join class'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (classes.isEmpty && !loading)
          Panel(
            child: Text(
              teacher
                  ? 'Create a class to start publishing assignments.'
                  : 'Join a class with the code from your teacher.',
            ),
          ),
        for (final room in byDeadline)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.school_outlined, color: accent),
                  title: Text(
                    room['name'] as String,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    teacher
                        ? '${room['subject']} · ${room['student_count']} enrolled'
                        : '${room['subject']} · Teacher: ${room['teacher_name'] ?? 'Unavailable'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => onOpen(room['id'] as String),
                ),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Deadline: ${classDeadlineLabel(context, room['deadline'] as String?)}',
                    ),
                    if (teacher)
                      TextButton.icon(
                        onPressed: () => onEdit(room),
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: const Text('Edit class'),
                      ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget metric(IconData icon, String label, int value) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: accent),
        Text(
          '$value',
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
        ),
        Text(label),
      ],
    ),
  );
}

class ClassDialog extends StatefulWidget {
  const ClassDialog({
    super.key,
    required this.teacher,
    required this.onSaved,
    this.details,
  });
  final bool teacher;
  final Json? details;
  final Future<void> Function(String) onSaved;

  @override
  State<ClassDialog> createState() => _ClassDialogState();
}

class _ClassDialogState extends State<ClassDialog>
    with RequestState<ClassDialog> {
  late final input = TextEditingController(
    text: widget.details?['name'] as String?,
  );
  late final subject = TextEditingController(
    text: widget.details?['subject'] as String?,
  );
  late DateTime? deadline = DateTime.tryParse(
    widget.details?['deadline'] as String? ?? '',
  );

  String get action => !widget.teacher
      ? 'Join class'
      : widget.details == null
      ? 'Create class'
      : 'Save class';

  @override
  void dispose() {
    input.dispose();
    subject.dispose();
    super.dispose();
  }

  Future<void> chooseDeadline() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: deadline ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(9999, 12, 31),
    );
    if (mounted && selected != null) setState(() => deadline = selected);
  }

  Future<void> submit() => run(() async {
    final date = deadline;
    if (widget.teacher && date == null) {
      throw Exception('Select a class deadline.');
    }
    final result = await api(
      !widget.teacher
          ? 'join-class'
          : widget.details == null
          ? 'create-class'
          : 'update-class',
      {
        widget.teacher ? 'name' : 'code': input.text.trim(),
        if (widget.details != null) 'class_id': widget.details!['id'],
        if (date != null) ...{
          'subject': subject.text.trim(),
          'deadline': date.toIso8601String().split('T').first,
        },
      },
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    await widget.onSaved(result['id'] as String);
  });

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.details == null ? action : 'Edit class'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: input,
          autofocus: true,
          textCapitalization: widget.teacher
              ? TextCapitalization.words
              : TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: widget.teacher ? 'Class name' : 'Class code',
          ),
          onSubmitted: widget.teacher || pending ? null : (_) => submit(),
        ),
        if (widget.teacher) ...[
          const SizedBox(height: 12),
          field('Subject name', subject),
          OutlinedButton.icon(
            onPressed: pending ? null : chooseDeadline,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              deadline == null
                  ? 'Choose deadline'
                  : classDeadlineLabel(context, deadline!.toIso8601String()),
            ),
          ),
        ],
        status(),
      ],
    ),
    actions: [
      TextButton(
        onPressed: pending ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: pending ? null : submit, child: Text(action)),
    ],
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
  const PublishForm({
    super.key,
    required this.classroom,
    required this.onSaved,
  });
  final String classroom;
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
            items: [
              const DropdownMenuItem(
                value: 'Written',
                child: Text('Written or handwritten'),
              ),
              for (final language in codeLanguages)
                DropdownMenuItem(value: language, child: Text(language)),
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
                        'class_id': widget.classroom,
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
    required this.studentId,
    required this.assignment,
    required this.onSaved,
  });
  final String studentId;
  final Json assignment;
  final Future<void> Function() onSaved;
  @override
  State<SubmissionForm> createState() => _SubmissionFormState();
}

class _SubmissionFormState extends State<SubmissionForm>
    with RequestState<SubmissionForm> {
  final answer = TextEditingController();
  final reflection = TextEditingController();
  final events = <String>[];
  String? diagnostic;
  String? revision;
  Uint8List? photo;
  bool codePassed = false;
  bool instructions = false;
  bool submitting = false;
  late bool wasHidden;
  late int tabSwitches;
  late final JSFunction visibility;

  String get switchKey =>
      'assignment-switches:${widget.studentId}:${widget.assignment['id']}';

  @override
  void initState() {
    super.initState();
    tabSwitches =
        int.tryParse(web.window.sessionStorage.getItem(switchKey) ?? '') ?? 0;
    wasHidden = web.document.hidden;
    visibility = ((web.Event _) {
      final hidden = web.document.hidden;
      if (hidden && !wasHidden && !submitting) {
        tabSwitches++;
        web.window.sessionStorage.setItem(switchKey, '$tabSwitches');
        record('Assignment tab hidden');
      }
      wasHidden = hidden;
    }).toJS;
    web.document.addEventListener('visibilitychange', visibility);
  }

  @override
  void dispose() {
    web.document.removeEventListener('visibilitychange', visibility);
    for (final field in [answer, reflection]) {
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
        photo = bytes;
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
    final language = widget.assignment['kind'] as String;
    final coding = codeLanguages.contains(language);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title(widget.assignment['title'] as String),
          Text(
            'Tab switches: $tabSwitches · 1 mark deducted per switch',
            style: const TextStyle(color: muted),
          ),
          Text(
            rows(
              widget.assignment['rubric'],
            ).map((row) => row['clo']).join(' · '),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: false,
                label: Text(coding ? 'Submit code' : 'Your answer'),
              ),
              const ButtonSegment(value: true, label: Text('Instructions')),
            ],
            selected: {instructions},
            onSelectionChanged: (values) =>
                setState(() => instructions = values.single),
          ),
          const SizedBox(height: 14),
          if (instructions)
            SelectableText(widget.assignment['prompt'] as String)
          else ...[
            field(
              coding
                  ? '$language source'
                  : 'Written answer or corrected transcription',
              answer,
              lines: 9,
              code: coding,
            ),
            if (language == 'Java')
              const Text(
                'Use a Main class with a public static void main method.',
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
                              'kind': language,
                            });
                            if (!mounted) return;
                            codePassed = result['diagnostic'] == null;
                            diagnostic =
                                result['diagnostic'] as String? ??
                                '$language code check passed.';
                            record('$language code checked');
                          }),
                    icon: const Icon(Icons.rule),
                    label: const Text('Check code'),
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
                              'kind': language,
                            });
                            if (!mounted) return;
                            codePassed = result['ok'] == true;
                            diagnostic = result['output'] as String;
                            record(
                              result['ok'] == true
                                  ? '$language run completed'
                                  : '$language run failed',
                            );
                          }),
                    icon: const Icon(Icons.play_arrow),
                    label: Text('Run $language'),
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
            if (photo != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.memory(
                    photo!,
                    height: 104,
                    semanticLabel: 'Uploaded assignment photo',
                  ),
                ),
              ),
            if (diagnostic != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: codePassed
                      ? const Color(0xffe3f6ec)
                      : const Color(0xfffbe8e9),
                  borderRadius: BorderRadius.circular(8),
                ),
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
              'Reflection (required) · Explain one decision',
              reflection,
              lines: 3,
            ),
            status(),
            FilledButton(
              onPressed: pending
                  ? null
                  : () => run(() async {
                      submitting = true;
                      try {
                        await api('submit', {
                          'assignment': widget.assignment['id'],
                          'answer': answer.text,
                          'reflection': reflection.text,
                          'events': events,
                          'tab_switches': tabSwitches,
                        });
                        web.window.sessionStorage.removeItem(switchKey);
                        if (mounted) await widget.onSaved();
                      } finally {
                        submitting = false;
                      }
                    }),
              child: const Text('Submit for review'),
            ),
          ],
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
    final tabSwitches = widget.submission['tab_switches'] as int? ?? 0;
    final released = widget.submission['released'] as Json?;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('Review · ${widget.submission['student']}'),
          Text('Draft source · ${draft['source']}'),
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
          const Text(
            'Check the review status and feedback for your submissions.',
          ),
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
                      ? 'Review pending'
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
              release == null ? 'Review pending' : 'Feedback released',
              pending: release == null,
            ),
          ),
        ),
        if (release == null) ...[
          const Panel(
            child: ListTile(
              leading: Icon(Icons.check_circle, color: accent),
              title: Text('Submission received'),
              subtitle: Text('Waiting for review from your teacher.'),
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
                    title('Marks by CLO'),
                    Text(
                      'Final: $finalScore / $maximum',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: accent,
                      ),
                    ),
                  ],
                ),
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
                title('Teacher comment'),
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
