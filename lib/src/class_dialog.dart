part of '../main.dart';

/// Collects details for creating, editing, or joining a class.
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

/// Chooses the fields and API request for the requested class action.
class _ClassDialogState extends State<ClassDialog>
    with RequestState<ClassDialog> {
  late final input = TextEditingController(
    text: widget.details?['name'] as String?,
  );
  late final subject = TextEditingController(
    text: widget.details?['subject'] as String?,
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

  Future<void> submit() => run(() async {
    final result = await api(
      !widget.teacher
          ? 'join-class'
          : widget.details == null
          ? 'create-class'
          : 'update-class',
      {
        widget.teacher ? 'name' : 'code': input.text.trim(),
        if (widget.details != null) 'class_id': widget.details!['id'],
        if (widget.teacher) 'subject': subject.text.trim(),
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
