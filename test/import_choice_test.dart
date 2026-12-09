import 'package:assignment_app/src/import_choice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (action, expected) in [
    ('Replace', 'extracted text'),
    ('Append', 'existing text\n\nextracted text'),
    ('Cancel', null),
  ]) {
    testWidgets('$action handles existing attachment text', (tester) async {
      String? selected = 'pending';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  selected = await chooseImportedText(
                    context,
                    'existing text',
                    'extracted text',
                  );
                },
                child: const Text('Import'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Import'));
      await tester.pumpAndSettle();
      expect(selected, 'pending');
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(selected, expected);
    });
  }
}
