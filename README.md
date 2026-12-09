# Assignment Studio

Assignment Studio is a Flutter web prototype for supervised, course-learning-outcome (CLO) assessment. Teachers publish questions, optional reference solutions and question papers with marks. Students write answers or run Python, C++, Java, C#, or Dart. The app prepares an automatic grading estimate and lets teachers correct criterion marks, add feedback, and release the result.

## Run locally

Install Flutter 3.38.9 (Dart 3.10) and Python 3.10+. Install Tesseract with English language data if you want image transcription. Install Docker if you want to run submitted code or check compiled languages. Install Poppler (`pdftotext`, `pdfinfo`, and `pdftoppm`) for PDF attachments. Scanned PDFs use Tesseract and support up to 10 pages. Install English Tesseract language data for OCR.

Clone the repository and open a terminal in the checkout.

```sh
git clone https://github.com/Arshadqais/Assignment-App.git
cd Assignment-App
```

Build the web app and start the server.

```sh
flutter pub get --enforce-lockfile
flutter analyze
flutter build web --no-web-resources-cdn
python3 server.py --port 3000
```

Open `http://127.0.0.1:3000` in your browser. On Windows, use `py -3 server.py` if `python3` is unavailable. Rebuild Flutter after UI changes and refresh the browser. Use `python3 server.py --port 3000` to run on port 3000 if 8080 is in use. On Linux, you can also build with Docker.

```sh
docker run --rm -v "$PWD:/app" -w /app instrumentisto/flutter:3.38.9 \
  bash -lc 'flutter pub get --enforce-lockfile && flutter analyze && flutter build web --no-web-resources-cdn && chmod -R a+rX build/web'
```

## Run on macOS

Install [Flutter 3.38.9](https://docs.flutter.dev/install/archive) for your Mac's processor and add its `bin` directory to your shell's `PATH`. With [Homebrew](https://brew.sh/) installed, install Python and Tesseract:

```sh
brew install python tesseract
git clone https://github.com/Arshadqais/Assignment-App.git
cd Assignment-App
flutter pub get --enforce-lockfile
flutter analyze
flutter build web --no-web-resources-cdn
python3 server.py
```

Open `http://127.0.0.1:8080` in your browser and register separate teacher and student accounts. Start Docker Desktop and prepare the images below if you want to run code submissions. Fallback grading works without an OpenAI key.

## Enable code runners

Start Docker Desktop on macOS or your local Docker daemon on Linux. From the project folder, prepare the languages you plan to run:

```sh
docker pull python:3.12-alpine
docker pull gcc:14
docker pull eclipse-temurin:21-jdk
docker build -t assignment-studio-dotnet:8.0 runners/dotnet
docker pull dart:stable
```

Use standalone programs with standard libraries. Java submissions use `Main.java` and a `Main` class. C# supports a single `Program.cs` on .NET 8. Programs run without network access or interactive input. Python syntax checking also works without Docker.

## Create a question paper

Type or paste the paper, or choose **Attach question paper** to import editable text from a PDF, DOCX, text, Markdown, source code, or supported image. Attach a separate reference solution if you have one. Only the question paper is visible to students.

Put marks on each part heading, for example:

```text
Total Marks: 10
Part (a): Define the base class [6 marks]
Declare an abstract method named monthly_update.

Part (b): Implement the derived class [4 marks]
Apply five percent interest in monthly_update.
```

**Check marks** previews the detected parts and total. The app checks the marks again when publishing and rejects a stated total that disagrees with the parts. A paper with only a total is graded as one part. Teachers and students can see the points earned for each part in feedback.

## Coding assignments with multiple questions

Choose a programming language and put up to six numbered questions in one question paper. For example:

```text
Question 1: Print a multiplication table. marks(10)
Question 2: Print hello world. marks(5)
```

Paste or attach one optional teacher reference and label each solution with its question number. In Python, put `# Solution 1` and `# Solution 2` on their own lines at the start of their respective solutions. Use `// Solution 1` and `// Solution 2` in C++, Java, C#, or Dart. **Check marks and reference** previews the point limits and reference matches. The teacher reference editor supports the same code suggestions and Tab acceptance as the student editor.

Students use one editor and the same numbered comments. **Check code** and **Run** use the complete file. For grading, each numbered section is matched to its question and optional reference; marks and feedback are reported per question. Code before the first numbered comment can be used by the complete program, so put any code you want graded inside the relevant solution section.

Marks colors follow the final percentage. Scores of 90% and above use dark green, 80–89% lighter green, 70–79% gold, 60–69% amber, 50–59% orange, and below 50% red.

## Deadlines and paste activity

Deadlines are selected and displayed in the browser’s local time zone and stored in UTC. The server closes submissions when the assessment deadline passes. Older assignments with no deadline stay open.

The code editor suggests language-specific completions as you type. In Python, type `p` for `print()` or `f` for `for`, then click a suggestion or press Tab to accept the first one. A close typo such as `pritn` offers **Auto-correct: print()** when it has a single matching correction. Corrections apply when you accept them. Supported browser paste events in written, quiz, and code answer editors add to the activity count. The submission records a paste excerpt when it can locate the sample uniquely in the final answer. Paste events do not deduct marks.

## Review and reports

The teacher review queue shows the number of recorded pastes beside each submission. Open a submission for its similarity breakdown, submission timestamp, and time from first opening the assessment to submitting it. This elapsed time includes time spent away from the assessment. Older submissions with no recorded open time show it as unavailable.

Open **Marks** or **My feedback** to see the teacher-approved score, criterion marks, and feedback. Historical results may still show deductions from before the review workflow changed. Teachers can inspect same-assessment peer overlap and the submitted answers in **Submission reports**.

The Flutter frontend has 25 Dart files under `lib/`. `lib/main.dart` starts the app and declares the Dart parts in `lib/src/`. Widget documentation describes what each component renders or manages. Student grade summaries and details live in `marks_card.dart` and `marks_details.dart`. The annotated answer and grading findings are composed by `answer_feedback.dart` and `findings_section.dart`.

## Tab-switch activity

While an assignment is open, the browser records when its page becomes hidden. Teachers can use the recorded count as context. New releases have no automatic tab-switch deduction. Existing released scores are preserved.

## Demonstrate the workflow

1. Open **Teacher portal**, create an account, and choose **Create class** on the dashboard. Enter the class name and subject. The signed-in teacher owns the class. Open the class to copy its join code.
2. Open the class and select **New assignment or quiz**. Choose Written, Quiz (short answer), or a programming language. Type the question paper or attach a file, add an optional reference solution, and set a deadline. Each assessment lives inside the selected class.
3. Sign out, open **Student portal**, and create a student account. Select **Join class** and enter the teacher's code. Repeat with another class code to join another class using the same account. See all joined classes with their subjects, teachers, and next deadlines on the dashboard. Open a class or switch classes using the **Class** menu.
4. Open an assignment. For written work, type an answer. For coding work, enter the source, check it, and run it. Add an optional reflection and submit. Save the receipt shown after submission.
5. Sign back in as the teacher. Open **Submission reports**, inspect the answer and automatic estimate, then choose **Review and release**. Enter criterion marks and feedback.
6. Sign in as the student and open **My feedback** for the selected class to check your submission status, receipt, and released marks.
7. Submit similar answers from multiple accounts for the same assessment. In the teacher’s **Submission reports**, select a submission and open **Compare submissions** in **Peer similarity review**. The list includes all other students’ submissions for that assignment, sorted by highest overlap. Choose **Compare** to view the two answers question by question. Teal marks the selected pair’s overlap, red marks known error lines, and amber marks recorded pastes.

## Automatic grading

Set `OPENAI_API_KEY` in the server process to use AI grading. Optionally set `OPENAI_MODEL` to an OpenAI model that supports JSON responses. The API receives the question, reference, rubric, student answer, and any code diagnostic. Keep the key server-side and use fictitious data for the demo.

The grader compares the answer against the rubric and reference. AI responses are checked for criterion identifiers, mark bounds, and quoted evidence. The deterministic fallback can flag an empty or copied question and produces a conservative provisional estimate. It has limited wording and negation checks, and teachers should use their judgment for paraphrases, errors, or alternate correct answers. Students see official grades after a teacher releases them. Regrading updates the automatic estimate separately from the released result.

This single-machine demo stores accounts, class memberships, assignments, and feedback locally in `.assignment-data/`. New stores use SQLite. To migrate a prior JSON installation, stop the server and run `python3 scripts/migrate_storage.py`. The migration preserves the original JSON, makes a backup, and checks the SQLite copy before switching. Questions, criterion results and feedback revisions are stored in their parent record payloads. Demo records created before classroom accounts stay in that file and are outside the class-scoped portals. Use fictitious data and keep the server on loopback. English OCR accuracy varies with handwriting and photo quality. Code runs in restricted containers. Compiler diagnostics appear in the assignment workspace. Automated unit-test grading, document-level mistake annotations and external plagiarism search remain future work.


## Windows setup

Install Flutter 3.38.9 and Python 3.10 or newer. Put Flutter and any optional Tesseract, Poppler, or Docker executables on PATH. From the repository in PowerShell run:

```powershell
.\scripts\setup.ps1
.\scripts\start.ps1
```

On Linux or macOS, use the [local commands](#run-locally). To check optional tools, run `python3 scripts/check_dependencies.py`. Optional tool installation names vary by OS. Ubuntu provides `tesseract-ocr`, `tesseract-ocr-eng`, and `poppler-utils`. Homebrew provides `tesseract` and `poppler`. Docker Desktop provides Docker on Windows and macOS.

## Attachments and demo data

Teachers can import PDF, DOCX, UTF-8 text, supported source files, PNG, and JPEG. The extracted text remains editable. When text already exists, choose **Replace**, **Append**, or **Cancel**. Removing an attachment leaves edited text in the editor. Original files are stored under `.assignment-data/attachments/` and are downloaded through role-checked routes. Set `ASSIGNMENT_MAX_UPLOAD_MB` in the server process environment to change the default 20 MiB limit. The server reports the active limit at `/api/health`.

With the server running on port 3000, run `python3 scripts/seed_demo.py` (or `py -3 scripts/seed_demo.py` on Windows). The command creates new fictitious accounts and prints credentials, the class code, and a directory with sample answer files. The written and Python assignments are already published in the demo class.

## Presentation walkthrough

1. Start the app and seed the demo data. Sign in as the demo teacher to show the sample class and its assignments.
2. Open a new question-based assignment. Set the deadline, add CLO criteria, and show how the total updates. Attach a paper or text file and review the extracted text.
3. Sign in as the demo student. Open the written demo assignment, enter the sample text answer. Refresh the tab to demonstrate draft recovery, then submit and show the receipt.
4. Sign back in as the teacher. Open the student report, download the original answer, review the provisional estimate, then enter marks and release feedback.
5. Sign in as the student and open **My feedback** to show the official grade.
6. If the Python runner image is available, open the coding assignment, enter the sample source, then use **Check Code** and **Run**.

## Tests

```sh
python3 -m unittest discover -s tests -v
flutter pub get --enforce-lockfile
flutter analyze
flutter test
flutter build web --no-web-resources-cdn
```

The OCR regression tests use Pillow and DejaVu Sans to generate fixtures. They skip when fixture or OCR dependencies are unavailable.
