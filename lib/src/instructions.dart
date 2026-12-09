part of '../main.dart';

const instructionGroups = <String, Map<String, String>>{
  'Getting started': {
    'Choose a portal and sign in':
        'Choose Teacher portal to manage a class or Student portal to join one. Use the same portal when you sign back in. To switch roles, sign out from the menu and choose the other portal.',
    'Create an account':
        'Choose Create account and enter your full name and an email ending in .com with at most 20 characters. Start your 3–30 character name with a letter and leave out digits. Use 8–128 password characters with a capital letter, number and symbol. Spaces are allowed after the first character.',
  },
  'Teacher activities': {
    'Create, edit or switch classes':
        'In Dashboard, choose Create class and enter a name and subject. Use Edit class on a class card to update its details. Open a class and use the Class menu to switch between classes.',
    'Share the class code':
        'Open a class and select the Code button beside the Class menu. This copies the code you can share with students so they can join.',
    'Create an assignment or quiz':
        'Open a class and choose New assignment or quiz. Enter a title, select Written, Quiz or a programming language, and choose a deadline. Enter each prompt in its own block, add CLO criteria and optionally enter a private reference answer. Use Add question to add up to six questions. Save a draft or review Total marks and publish.',
    'Attach a question or reference file':
        'Use Attach question file or Attach reference in the matching block. Choose a PDF, DOCX, text file, code file, PNG or JPEG. Scanned pages require OCR. Review the extracted text before publishing. If you already have a complete paper, turn on Use a question paper and use Check marks before publishing.',
    'Review submissions and compare answers':
        'Open Reports for the selected class and choose a submission to see the provisional grade and answer. Choose Review and release to set the official marks and feedback. Peer similarity is available for review.',
  },
  'Student activities': {
    'Join or switch classes':
        'In Dashboard, choose Join class and enter the code from your teacher. Open the class card to see its assignments. Use the Class menu to switch between joined classes.',
    'Open an assignment and answer questions':
        'Open Assignments and select an assessment before its deadline. Read the prompt and marks for each question, then use the corresponding answer box. Check Total marks below the questions.',
    'Check or run code':
        'For programming questions, write your code and use Check code to find diagnostics. Use Run to inspect the output when the language runner is available.',
    'Submit an assignment':
        'Complete every answer and choose Submit assignment before the deadline. Reflection is optional. Keep the receipt shown in the confirmation.',
    'View marks and feedback':
        'Open My feedback for the selected class. After your teacher releases the grade, open the result to see the official marks and feedback.',
  },
};

Future<void> showStudioInstructions(BuildContext context, String? role) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Instructions'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final group in instructionGroups.entries)
                  ExpansionTile(
                    title: Text(group.key),
                    tilePadding: EdgeInsets.zero,
                    initiallyExpanded: group.key == (switch (role) {
                      'teacher' => 'Teacher activities',
                      'student' => 'Student activities',
                      _ => 'Getting started',
                    }),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final activity in group.value.entries)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activity.key,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(activity.value),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
