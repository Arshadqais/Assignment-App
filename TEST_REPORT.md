# Test report

## Automated checks

| Check | Result |
| --- | --- |
| `python3 -B -m unittest discover -s tests -v` | 15 passed. Covers registration field rules, authentication, class membership, deadline enforcement, resubmission authorization, original attachment access, import formats and errors, grading fallback, mocked AI response validation, teacher approval, migration, restart persistence, and Python container execution and timeout. |
| `flutter pub get --enforce-lockfile` | Completed using Flutter 3.38.9. |
| `flutter analyze --no-pub` | No issues found. |
| `flutter test --no-pub --reporter expanded` | 3 passed. Covers the Replace, Append and Cancel dialog behaviors. |
| `flutter build web --no-pub --no-web-resources-cdn` | Completed and served the JavaScript bundle, fonts and campus image. Flutter emitted a missing Cupertino icon-font warning. |
| `PYTHONPATH=. python3 -B tests/browser_demo.py` | Passed in headless Chromium. In authenticated sessions, a student uploaded an original file, recovered the draft after refresh, and submitted. A teacher saved and recovered a draft, corrected the score, and released it. The student API then returned the approved score. |
| Demo data script | Created a fictitious class, teacher, student, written assignment, and Python assignment against an isolated server. |

## Coverage limits

- Live OpenAI grading was unavailable in this run. The paraphrase scored by a mocked provider response verifies result validation, not the provider's accuracy on academic answers. Deterministic grading remains a provisional estimate.
- Only Python container execution was tested. The C++, Java, C#, and Dart runner images were absent.
- Windows and macOS setup and OCR were not executed in the Linux Cloud environment.
- Core relational records use SQLite. Questions, criteria, answers and grading history remain nested within their parent record payloads.
- Teacher drafts are local to a browser and class. The paper-based authoring mode remains separate. Attachment previews use editable extracted text and a download for the original; inline original PDF/DOCX preview and abandoned-upload cleanup are pending.

## Sign-in and assessment update

- The Python suite passed 19 tests. Added coverage for the publishing limit, retained paste evidence on a single coding question, numbered papers with 1, 3, 5, and 10 questions, and connected subparts in a generated DOCX.
- Flutter dependency installation, analysis, 3 widget tests, and the web build passed.
- Chromium verified direct sign-in, two independent Python workspaces, draft recovery, submission, teacher correction, and release.
- The supplied attachment contained requirements only. The named Advanced Programming DOCX and macOS runtime were unavailable for direct verification.
