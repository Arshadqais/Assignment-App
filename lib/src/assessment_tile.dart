part of '../main.dart';

bool deadlinePassed(Json assignment) {
  final deadline = DateTime.tryParse(assignment['deadline'] as String? ?? '');
  return deadline != null && !deadline.isAfter(DateTime.now());
}

String assessmentDeadlineLabel(BuildContext context, Json assignment) {
  final deadline = DateTime.tryParse(
    assignment['deadline'] as String? ?? '',
  )?.toLocal();
  if (deadline == null) return 'No deadline';
  final locale = MaterialLocalizations.of(context);
  return '${locale.formatFullDate(deadline)} · ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(deadline))} ${deadline.timeZoneName}';
}

Widget assignmentTile(
  BuildContext context,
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
      '${assignment['kind']} · ${assessmentDeadlineLabel(context, assignment)}',
    ),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StatusPill(status, pending: status == 'Closed'),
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
