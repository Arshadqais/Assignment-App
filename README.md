# Assignment Studio

Assignment Studio is a Flutter web prototype for supervised, course-learning-outcome (CLO) assessment. Teachers publish questions, optional reference solutions and question papers with marks. Students write answers, transcribe an image, or run Python, C++, Java, C#, or Dart. The app automatically grades submissions against the teacher reference and rubric. Teachers view read-only reports with grading findings, activity and peer similarity.

## Run locally

Install Flutter 3.38.9 (Dart 3.10) and Python 3.10+. Install Tesseract with English language data if you want image transcription. Install Docker if you want to run submitted code or check compiled languages. Install Poppler (`pdftotext`) for text-based PDF attachments. Scanned pages can be imported as PNG or JPEG with Tesseract.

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
python3 server.py
```

Open `http://127.0.0.1:8080` in your browser. On Windows, use `py -3 server.py` if `python3` is unavailable. Rebuild Flutter after UI changes and refresh the browser. Use `python3 server.py --port 3000` to run on port 3000 if 8080 is in use. On Linux, you can also build with Docker.

```sh
docker run --rm -v "$PWD:/app" -w /app instrumentisto/flutter:3.38.9 \
  bash -lc 'flutter pub get --enforce-lockfile && flutter analyze && flutter build web --no-web-resources-cdn'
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

The code editor suggests language-specific completions as you type. In Python, type `p` for `print()` or `f` for `for`, then click a suggestion or press Tab to accept the first one. A close typo such as `pritn` offers **Auto-correct: print()** when it has a single matching correction. Corrections apply when you accept them. Students can use **Paste code** in the code editor. Supported browser paste events in written, quiz, and code answer editors add to the activity count. The submission records a paste excerpt when it can locate the sample uniquely in the final answer. Paste events do not deduct marks.

## Review and reports

The teacher review queue highlights submissions with recorded pastes in red. Open a submission for its similarity breakdown, submission timestamp, and time from first opening the assessment to submitting it. This elapsed time includes time spent away from the assessment. Older submissions with no recorded open time show it as unavailable.

Open **Marks** from the student drawer to see the final score, the grade before deductions, coverage of terms in the teacher's solution, and grading feedback for each submission. Click **Feedback** beside the score for points earned per criterion, deductions, and the submitted answer with numbered lines. Red marks errors with a known line, purple marks peer overlap, and amber marks recorded pastes. The feedback also lists missing evidence and matching excerpts. Peer similarity compares submissions for the same assessment and flags overlap for review. It does not deduct points. Peer names are visible only to the teacher.

The Flutter frontend has 25 Dart files under `lib/`. `lib/main.dart` starts the app and declares the Dart parts in `lib/src/`. Widget documentation describes what each component renders or manages. Student grade summaries and details live in `marks_card.dart` and `marks_details.dart`. The annotated answer and grading findings are composed by `answer_feedback.dart` and `findings_section.dart`.

## Tab-switch deductions

While an assignment is open, the browser counts each time its page becomes hidden, including switching tabs or minimizing the window. The teacher review shows the recorded count. When the app publishes the grade, the server subtracts one mark per recorded switch from the automatic grade, with a minimum final score of zero. The released feedback shows the deduction and final score. The browser reports this activity, so treat it as such when reviewing the work. Counts persist in the same browser tab until submission.

## Demonstrate the workflow

1. Open **Teacher portal**, create an account, and choose **Create class** on the dashboard. Enter the class name and subject. The signed-in teacher owns the class. Open the class to copy its join code.
2. Open the class and select **New assignment or quiz**. Choose Written, Quiz (short answer), or a programming language. Type the question paper or attach a file, add an optional reference solution, and set a deadline. Each assessment lives inside the selected class.
3. Sign out, open **Student portal**, and create a student account. Select **Join class** and enter the teacher's code. Repeat with another class code to join another class using the same account. See all joined classes with their subjects, teachers, and next deadlines on the dashboard. Open a class or switch classes using the **Class** menu.
4. Open an assignment. For written work, type an answer or upload a PNG or JPEG and correct the transcription. For coding work, enter the source, check it, and run it. Add a reflection and submit.
5. Sign back in as the teacher. In **Submission reports**, inspect the answer, automatic grade, errors, missing evidence, activity, and closest peer match.
6. Sign in as the student and open **My feedback** for the selected class to check your submission status, receipt, and released marks.
7. Submit similar answers from multiple accounts for the same assessment. In the teacher’s **Submission reports**, select a submission and open **Compare submissions** in **Plagiarism review**. The list includes all other students’ submissions for that assignment, sorted by highest overlap. Choose **Compare** to view the two answers question by question. Teal marks the selected pair’s overlap, red marks known error lines, and amber marks recorded pastes.

## Automatic grading

Set `OPENAI_API_KEY` in the server process to use AI grading. Optionally set `OPENAI_MODEL` to an OpenAI model that supports JSON responses. The API receives the question, reference, rubric, student answer, and any code diagnostic. Keep the key server-side and use fictitious data for the demo.

The grader compares the answer with the reference and evaluates the marked steps in each part. The match percentage is the earned points divided by the possible rubric points, before tab deductions. The app immediately publishes the final score and feedback. The teacher report also lists errors or missing evidence and separate same-assessment peer similarity signals.

If AI is unavailable, the app labels the result as a fallback and estimates part marks from requirement and reference term coverage. This fallback checks wording and tokens, so paraphrases and alternative implementations may score differently. Previously submitted results keep their original release status.

This single-machine demo stores accounts, class memberships, assignments, and feedback locally in `.assignment-data/`. Demo records created before classroom accounts stay in that file and are outside the class-scoped portals. Use fictitious data and keep the server on loopback. English OCR accuracy varies with handwriting and photo quality. Code runs in restricted containers. Compiler diagnostics appear in the assignment workspace. Automated unit-test grading, document-level mistake annotations and external plagiarism search remain future work.
