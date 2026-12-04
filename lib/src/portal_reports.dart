part of '../main.dart';

enum PortalReport { summary, marks }

/// Provides role-specific navigation for classes, submissions, and marks.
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

/// Displays the selected report and its submission or marks entries.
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
