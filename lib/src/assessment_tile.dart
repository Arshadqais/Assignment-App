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

/// Builds an assessment row with its type, deadline, and status.
Widget assignmentTile(
  BuildContext context,
  Json assignment, {
  required String status,
  VoidCallback? onTap,
  String? actionLabel,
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
      '${assignment['kind']} · ${assessmentDeadlineLabel(context, assignment)}${actionLabel == null ? '' : '\n$actionLabel'}',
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
