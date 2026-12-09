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

  Widget destination(
    IconData icon,
    String label,
    VoidCallback action, {
    bool signOut = false,
  }) {
    final iconColor = signOut ? warning : accent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: stroke),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 12),
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: signOut
                  ? const Color(0xffffecee)
                  : const Color(0xffe8f2ff),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: iconColor, size: 20),
          ),
          title: Text(
            label,
            style: TextStyle(
              color: signOut ? warning : ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: signOut
              ? null
              : const Icon(Icons.chevron_right, color: muted, size: 19),
          onTap: action,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teacher = user['role'] == 'teacher';
    final menu = SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
        children: [
          Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              gradient: headerGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x2effffff),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    teacher ? Icons.co_present_outlined : Icons.school_outlined,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user['name'] as String,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        teacher ? 'Teacher portal' : 'Student portal',
                        style: const TextStyle(color: Color(0xffe2f4ff)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          destination(Icons.school_outlined, 'Classes', onClasses),
          destination(
            Icons.event_note_outlined,
            'Assessment summary',
            () => onReport(PortalReport.summary),
          ),
          destination(
            Icons.bar_chart_outlined,
            'Marks',
            () => onReport(PortalReport.marks),
          ),
          destination(
            Icons.fact_check_outlined,
            teacher ? 'Submission reports' : 'My feedback',
            onFeedback,
          ),
          const SizedBox(height: 8),
          destination(Icons.logout, 'Sign out', onSignOut, signOut: true),
        ],
      ),
    );

    return Drawer(
      backgroundColor: canvas,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
            child: Image.asset(
              'assets/images/campus-library.webp',
              fit: BoxFit.cover,
              alignment: const Alignment(0.64, 0),
              excludeFromSemantics: true,
            ),
          ),
          const ColoredBox(color: Color(0x70f1f5f9)),
          menu,
        ],
      ),
    );
  }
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
        portalHeading(
          report == PortalReport.summary ? 'Assessment summary' : 'Marks',
          report == PortalReport.summary
              ? Icons.summarize_outlined
              : Icons.bar_chart,
        ),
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
