part of '../main.dart';

String classDeadlineLabel(BuildContext context, String? value) {
  final deadline = DateTime.tryParse(value ?? '');
  return deadline == null
      ? 'No deadline set'
      : MaterialLocalizations.of(context).formatFullDate(deadline);
}

/// Lists available classes and provides the actions for the active portal.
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
    String upcoming(Json room) =>
        (room['next_due'] as Json?)?['deadline'] as String? ?? '9999';
    final byDeadline = [...classes]
      ..sort((a, b) => upcoming(a).compareTo(upcoming(b)));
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
                    if (room['next_due'] case final Json due)
                      Text(
                        'Next due: ${due['title']} · ${assessmentDeadlineLabel(context, due)}',
                      )
                    else if (room['deadline'] != null)
                      Text(
                        'Class deadline: ${classDeadlineLabel(context, room['deadline'] as String?)}',
                      )
                    else
                      const Text('No upcoming deadline'),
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

  /// Builds a dashboard card for one class count.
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
