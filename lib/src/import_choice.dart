import 'package:flutter/material.dart';

Future<String?> chooseImportedText(
  BuildContext context,
  String existing,
  String imported,
) async {
  if (existing.trim().isEmpty) return imported;
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Import attachment text'),
      content: const Text(
        'Replace the current text or append the extracted text?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.pop(dialogContext, '$existing\n\n$imported'),
          child: const Text('Append'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, imported),
          child: const Text('Replace'),
        ),
      ],
    ),
  );
}
