part of '../main.dart';

/// Loads the session and switches between landing, teacher, and student views.
class Studio extends StatefulWidget {
  const Studio({super.key});

  @override
  State<Studio> createState() => _StudioState();
}

/// Tracks the signed-in user, active class, and selected assessment or report.
class _StudioState extends State<Studio> {
  static const instructionsSeenKey = 'assignment-studio:instructions-seen';
  Json? user;
  Json? data;
  String? portal;
  String? classroom;
  String? selected;
  String? error;
  PortalReport? report;
  int tab = -1;
  bool restoring = true;
  bool busy = false;
  bool showInstructionsPrompt = true;
  int request = 0;

  bool get teacher => user?['role'] == 'teacher';

  @override
  void initState() {
    super.initState();
    try {
      showInstructionsPrompt =
          web.window.localStorage.getItem(instructionsSeenKey) != 'true';
    } on Object {
      // The welcome option is still available if browser storage is blocked.
    }
    restore();
  }

  void dismissInstructionsPrompt() {
    if (!showInstructionsPrompt) return;
    setState(() => showInstructionsPrompt = false);
    try {
      web.window.localStorage.setItem(instructionsSeenKey, 'true');
    } on Object {
      // Keep the prompt dismissed for this session.
    }
  }

  void openInstructions() {
    dismissInstructionsPrompt();
    showStudioInstructions(context, user?['role'] as String? ?? portal);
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
        report = null;
        tab = -1;
        busy = false;
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> extendDeadline(Json assignment) async {
    final now = DateTime.now();
    final current = DateTime.tryParse(
      assignment['deadline'] as String? ?? '',
    )?.toLocal();
    final first = current != null && current.isAfter(now) ? current : now;
    final day = await showDatePicker(
      context: context,
      initialDate: first,
      firstDate: first,
      lastDate: DateTime(first.year + 5),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(first),
    );
    if (time == null || !mounted) return;
    final deadline = DateTime(
      day.year,
      day.month,
      day.day,
      time.hour,
      time.minute,
    );
    try {
      await api('extend-deadline', {
        'assignment': assignment['id'],
        'deadline': deadline.toUtc().toIso8601String(),
      });
      await refresh();
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Deadline extended.')));
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('$error')));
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

  Future<void> openAssessment(Json assessment) async {
    final id = assessment['id'] as String;
    final currentClass = classroom;
    final account = user;
    try {
      if (!deadlinePassed(assessment)) {
        await api('start-assessment', {'assignment': id});
      }
      if (mounted &&
          classroom == currentClass &&
          user == account &&
          tab == 0 &&
          report == null) {
        setState(() => selected = id);
      }
    } catch (e) {
      if (mounted)
        setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Widget portalTile(String role, IconData icon, String description) {
    final student = role == 'student';
    return Card(
      margin: EdgeInsets.zero,
      color: student ? const Color(0xffedf6ff) : Colors.white,
      elevation: 3,
      shadowColor: const Color(0x44213954),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: stroke),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => setState(() => portal = role),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 212),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xffdceafc),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(icon, color: accent, size: 30),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    student ? 'Student portal' : 'Teacher portal',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 19,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(description, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  const Icon(Icons.arrow_forward, color: accent, size: 19),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget portalChoices() {
    final student = portalTile(
      'student',
      Icons.person_outline,
      'View assignments, submit work, and check feedback.',
    );
    final teacher = portalTile(
      'teacher',
      Icons.groups_outlined,
      'Create classes and assignments, then review submissions.',
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 460
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [student, const SizedBox(height: 14), teacher],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: student),
                  const SizedBox(width: 14),
                  Expanded(child: teacher),
                ],
              ),
            ),
    );
  }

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
        ? const ['Dashboard', 'Assignments', 'Create', 'Reports']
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

    final screen = Scaffold(
      backgroundColor: Colors.transparent,
      drawer: user == null
          ? null
          : Builder(
              builder: (drawerContext) => PortalDrawer(
                user: user!,
                onClasses: () {
                  Scaffold.of(drawerContext).closeDrawer();
                  setState(() {
                    report = null;
                    selected = null;
                    tab = -1;
                  });
                },
                onFeedback: () {
                  Scaffold.of(drawerContext).closeDrawer();
                  setState(() {
                    report = null;
                    selected = null;
                    tab = teacher ? 2 : 1;
                  });
                },
                onReport: (target) {
                  Scaffold.of(drawerContext).closeDrawer();
                  setState(() {
                    report = target;
                    selected = null;
                  });
                },
                onSignOut: () {
                  Scaffold.of(drawerContext).closeDrawer();
                  signOut();
                },
              ),
            ),
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xff142b66),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(gradient: headerGradient),
        ),
        leading:
            report != null ||
                selected != null ||
                (user == null && portal != null)
            ? BackButton(
                onPressed: () => setState(() {
                  report = null;
                  selected = null;
                  if (user == null) portal = null;
                }),
              )
            : user != null
            ? const DrawerButton()
            : const Icon(Icons.school_outlined),
        title: const Text(
          'Assignment Studio',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Instructions',
            onPressed: openInstructions,
            icon: const Icon(Icons.help_outline),
          ),
          if (user != null && (selected != null || report != null))
            const DrawerButton(),
        ],
      ),
      bottomNavigationBar: user == null || report != null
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
                        maxWidth: user == null
                            ? 540
                            : teacher &&
                                  classroom != null &&
                                  tab == 1 &&
                                  report == null
                            ? 1180
                            : 760,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (error != null) Panel(child: Text(error!)),
                          if (showInstructionsPrompt && selected == null) ...[
                            Panel(
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text('New to Assignment Studio?'),
                                  FilledButton.tonalIcon(
                                    onPressed: openInstructions,
                                    icon: const Icon(Icons.menu_book_outlined),
                                    label: const Text('View instructions'),
                                  ),
                                  TextButton(
                                    onPressed: dismissInstructionsPrompt,
                                    child: const Text('Not now'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (user == null) ...[
                            if (portal == null) ...[
                              const StudioBanner(
                                heading: 'Welcome to\nAssignment Studio',
                                caption:
                                    'A classroom assessment platform\nfor programming and written tasks.',
                                welcome: true,
                              ),
                              const SizedBox(height: 12),
                              portalChoices(),
                            ] else
                              AuthForm(
                                key: ValueKey(portal),
                                role: portal!,
                                onSignedIn: signedIn,
                              ),
                          ] else if (report != null)
                            PortalReportView(
                              report: report!,
                              data: data ?? {},
                              teacher: teacher,
                            )
                          else ...[
                            if (selected == null) ...[
                              StudioBanner(
                                compactGreeting: true,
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
                                    'Submitted. Your teacher will review your grade.',
                                    nextTab: 1,
                                  ),
                                )
                              else ...[
                                portalHeading(
                                  teacher
                                      ? 'Class assignments'
                                      : 'My assignments',
                                  Icons.assignment_outlined,
                                ),
                                if (teacher)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: FilledButton.icon(
                                      onPressed: () => setState(() => tab = 1),
                                      icon: const Icon(Icons.add),
                                      label: const Text(
                                        'New assignment or quiz',
                                      ),
                                    ),
                                  ),
                                if (assignments.isEmpty)
                                  const Panel(
                                    child: Text(
                                      'No assignments have been published in this class.',
                                    ),
                                  ),
                                for (final row in assignments.reversed)
                                  assignmentTile(
                                    context,
                                    row,
                                    status: teacher
                                        ? 'Published'
                                        : submissions.any(
                                            (s) =>
                                                s['assignment'] == row['id'] &&
                                                s['resubmission_allowed'] !=
                                                    true,
                                          )
                                        ? 'Submitted'
                                        : deadlinePassed(row)
                                        ? 'Closed'
                                        : 'Open',
                                    onTap: teacher
                                        ? () => extendDeadline(row)
                                        : () => openAssessment(row),
                                    actionLabel: teacher
                                        ? 'Extend deadline'
                                        : null,
                                  ),
                                if (teacher)
                                  for (final row in assignments.reversed)
                                    ExpansionTile(
                                      title: Text(
                                        "${row['title']} · Submission status",
                                      ),
                                      children: [
                                        ListTile(
                                          title: const Text('Submitted'),
                                          subtitle: Text(
                                            (row['submitted_students'] as List)
                                                .join(', '),
                                          ),
                                        ),
                                        ListTile(
                                          title: const Text('Pending'),
                                          subtitle: Text(
                                            (row['pending_students'] as List)
                                                .join(', '),
                                          ),
                                        ),
                                      ],
                                    ),
                              ],
                            if (classroom != null && teacher && tab == 1)
                              PublishForm(
                                key: ValueKey(classroom),
                                classroom: classroom!,
                                teacherId: user!['id'] as String,
                                onSaved: () =>
                                    done('Assignment published.', nextTab: 0),
                              ),
                            if (classroom != null && teacher && tab == 2)
                              if (submission != null)
                                SubmissionReport(
                                  key: ValueKey(submission['id']),
                                  submission: submission,
                                  onReleased: refresh,
                                  assignment: assignments.firstWhere(
                                    (a) => a['id'] == submission['assignment'],
                                  ),
                                )
                              else ...[
                                portalHeading(
                                  'Submission reports',
                                  Icons.fact_check_outlined,
                                ),
                                if (submissions.isEmpty)
                                  const Panel(
                                    child: Text(
                                      'Student submissions will appear here.',
                                    ),
                                  ),
                                for (final assignment in assignments.reversed)
                                  if (submissions.any(
                                    (row) =>
                                        row['assignment'] == assignment['id'],
                                  )) ...[
                                    portalHeading(
                                      assignment['title'] as String,
                                      Icons.description_outlined,
                                    ),
                                    for (final row in submissions.reversed)
                                      if (row['assignment'] == assignment['id'])
                                        SubmissionReviewTile(
                                          submission: row,
                                          onTap: () => setState(
                                            () =>
                                                selected = row['id'] as String,
                                          ),
                                        ),
                                  ],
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

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: canvas,
        image: DecorationImage(
          image: AssetImage('assets/images/campus-library.webp'),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(Color(0x42e8f3ff), BlendMode.srcOver),
        ),
      ),
      child: screen,
    );
  }
}
