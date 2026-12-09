# Changelog

## Sign-in and assessment update

- Made Sign In the entry page with a role selector and live registration checklists. Restored academic email support.
- Enforced 20 marks for new assignments and added separate editors for numbered coding papers.
- Removed active tab-switch monitoring and coding reflection. Added provisional coding paste deductions with teacher override.

## Student answer controls

- Removed the Attach answer file, Paste code, and Record revision controls from student forms. Updated the student instructions and browser walkthrough.

## Assignment Studio FYP reliability update

- Replaced automatic text appending with an explicit Replace, Append, or Cancel dialog. Added bounded imports, original-file retention, role-checked download, staged file removal, PDF text and scanned-page extraction, and DOCX table text extraction.
- Added live registration warnings and password visibility. Registration requires a .com address with at most 20 characters. Kept existing password hashing and separate teacher and student portals.
- Added browser-local teacher drafts, assignment descriptions and instructions, deadline extensions, student submission status lists, and one-use teacher-authorized resubmission.
- Added per-question CLO criteria, criterion identifiers, computed totals, and bounded scores. Kept the separate question-paper mode for existing paper-based workflows.
- Made automatic marks provisional and introduced teacher correction, release, regrading, and revision history. Removed automatic tab-switch deductions for new releases. Kept historical grades and advisory similarity.
- Added draft recovery, optional reflection, submission receipts, and persistence before grading. Matched identical retries to the existing receipt.
- Added SQLite for new stores and an offline JSON migration with backup and validation. Kept nested question, answer, and grade payloads for compatibility.
- Added API health and dependency status, request deadlines, runner availability feedback, setup scripts, demo seeding and regression tests.

## Files

- Backend and storage · `server.py`, `storage.py`
- Frontend · `lib/main.dart`, `lib/src/api.dart`, `lib/src/assessment_tile.dart`, `lib/src/auth_form.dart`, `lib/src/feedback_view.dart`, `lib/src/import_choice.dart`, `lib/src/instructions.dart`, `lib/src/marks_card.dart`, `lib/src/publish_form.dart`, `lib/src/review_form.dart`, `lib/src/studio.dart`, `lib/src/submission_form.dart`
- Dependencies · `pubspec.yaml`, `pubspec.lock`
- Setup and demo · `.env.example`, `scripts/check_dependencies.py`, `scripts/migrate_storage.py`, `scripts/seed_demo.py`, `scripts/setup.ps1`, `scripts/start.ps1`
- Tests · `tests/test_server.py`, `tests/browser_demo.py`, `test/import_choice_test.dart`
- Documentation · `README.md`, `AUDIT.md`, `CHANGELOG.md`, `TEST_REPORT.md`
