part of '../main.dart';

const instructionGroups = <String, Map<String, String>>{
  'Getting started': {
    'Choose a portal and sign in':
        'Choose Teacher portal to manage a class or Student portal to join one. Use the same portal when you sign back in. To switch roles, sign out from the menu and choose the other portal.',
    'Create an account':
        'Choose Create account and enter your full name and email. Use 2–15 characters for your name, including at least two letters and no digits. Choose a password with 8–15 characters, at least one symbol such as ! or @, and no leading space.',
  },
  'Teacher activities': {
    'Create, edit or switch classes':
        'In Dashboard, choose Create class and enter a name and subject. Use Edit class on a class card to update its details. Open a class and use the Class menu to switch between classes.',
    'Share the class code':
        'Open a class and select the Code button beside the Class menu. This copies the code you can share with students so they can join.',
    'Create an assignment or quiz':
        'Open a class and choose New assignment or quiz. Enter a title, select Written, Quiz or a programming language, and choose a deadline. Enter each prompt in its own block, assign marks and optionally enter a private reference answer. Use Add question to add up to six questions, review Total marks, then publish.',
    'Attach a question or reference file':
        'Use Attach question file or Attach reference in the matching block. Choose a PDF with selectable text, DOCX, text file, code file, PNG or JPEG up to 5 MB. Review the imported text and edit it before publishing. If you already have a complete paper, turn on Use a question paper and use Check marks before publishing.',
    'Review submissions and compare answers':
        'Open Reports for the selected class and choose a submission to see the grade, findings and recorded activity. Open Compare submissions in Plagiarism review to compare answers by question. Similarity is shown for review and does not deduct marks.',
  },
  'Student activities': {
    'Join or switch classes':
        'In Dashboard, choose Join class and enter the code from your teacher. Open the class card to see its assignments. Use the Class menu to switch between joined classes.',
    'Open an assignment and answer questions':
        'Open Assignments and select an assessment before its deadline. Read the prompt and marks for each question, then use the corresponding answer box. Check Total marks below the questions.',
    'Attach an answer file or photo':
        'Choose Attach answer file in the matching answer block. Use a supported document, code file or image up to 5 MB. Review and correct the imported text, especially if you uploaded a photo of handwriting.',
    'Check or run code':
        'For programming questions, write or attach your code and use Check code to find diagnostics. Use Run to inspect the output when the language runner is available. Record revision adds a revision entry to the activity log.',
    'Submit an assignment':
        'Complete every answer and add the required reflection. Choose Submit and grade before the deadline. The app records answer pastes and deducts one mark per recorded tab switch, down to zero.',
    'View marks and feedback':
        'Open My feedback for the selected class. Choose Feedback beside the score to see the final marks, deductions and question-level comments.',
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
